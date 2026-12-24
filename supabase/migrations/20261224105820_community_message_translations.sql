-- Original-preserving, consent-gated message translation cache.
-- This migration adds storage contracts only. It does not enable chat, create a
-- translation worker, call an AI provider, or change any production database.

create table public.community_message_translations (
  id uuid primary key default gen_random_uuid(),
  message_id uuid not null
    references public.community_messages(id) on delete cascade,
  source_locale text not null
    check (source_locale = 'und' or source_locale ~ '^[A-Za-z]{2,3}(-[A-Za-z0-9]{2,8})*$'),
  target_locale text not null
    check (target_locale ~ '^[A-Za-z]{2,3}(-[A-Za-z0-9]{2,8})*$'),
  source_body_sha256 text not null
    check (source_body_sha256 ~ '^[0-9a-f]{64}$'),
  translated_body text
    check (translated_body is null or char_length(btrim(translated_body)) between 1 and 8000),
  translation_status text not null default 'ready'
    check (translation_status in ('ready', 'needs_review', 'stale', 'failed')),
  provider_key text not null
    check (provider_key in ('workers_ai', 'gemini', 'local', 'human_review')),
  model_id text not null default ''
    check (char_length(model_id) <= 100),
  prompt_version text not null
    check (prompt_version ~ '^[A-Za-z0-9][A-Za-z0-9._-]{0,39}$'),
  created_at timestamptz not null default now(),
  constraint community_message_translations_body_matches_status
    check (
      (translation_status in ('ready', 'needs_review') and translated_body is not null)
      or (translation_status in ('stale', 'failed') and translated_body is null)
    ),
  constraint community_message_translations_distinct_locale
    check (source_locale = 'und' or lower(source_locale) <> lower(target_locale)),
  unique (message_id, target_locale, source_body_sha256, prompt_version)
);

create index community_message_translations_message_target_idx
  on public.community_message_translations (message_id, target_locale, created_at desc);

alter table public.community_message_translations enable row level security;

revoke all on table public.community_message_translations from public, anon, authenticated;
grant select on public.community_message_translations to authenticated;

create policy community_message_translations_read
  on public.community_message_translations for select to authenticated
  using (
    exists (
      select 1
      from public.community_messages as m
      where m.id = message_id
        and m.translation_consent = true
        and m.moderation_status = 'visible'
        and (select private.community_can_read_room(m.room_id))
        and (
          translation_status = 'ready'
          or (
            translation_status = 'needs_review'
            and (select private.community_is_moderator())
          )
        )
    )
  );

comment on table public.community_message_translations is
  'Derived, consent-gated translations. community_messages.original_body remains canonical and immutable for client roles; translations are never written back to the original.';
comment on column public.community_message_translations.source_body_sha256 is
  'Server-computed SHA-256 of the exact canonical original body; a changed source body requires a new translation record.';
comment on column public.community_message_translations.provider_key is
  'Provenance label only. This migration does not configure or activate any translation provider.';
