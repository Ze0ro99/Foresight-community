\set ON_ERROR_STOP on

-- Disposable PostgreSQL integration fixture for the isolated CI database.
-- This deliberately supplies only the small auth surface used by the migration.
create role anon nologin;
create role authenticated nologin;
create schema auth;
create table auth.users (id uuid primary key);

-- Minimal Realtime fixture for the disposable CI database. Production Supabase
-- owns this schema and table; the migration only adds scoped RLS policies.
create schema realtime;
create table realtime.messages (
  id uuid primary key default gen_random_uuid(),
  topic text not null,
  extension text not null,
  payload jsonb
);
alter table realtime.messages enable row level security;
create function realtime.topic()
returns text
language sql
stable
as $function$
  select nullif(current_setting('realtime.topic', true), '');
$function$;

create function auth.uid()
returns uuid
language sql
stable
as $function$
  select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid;
$function$;

create function auth.jwt()
returns jsonb
language sql
stable
as $function$
  select coalesce(
    nullif(current_setting('request.jwt.claims', true), '')::jsonb,
    '{}'::jsonb
  );
$function$;

grant usage on schema auth, realtime to anon, authenticated;
grant execute on function auth.uid(), auth.jwt(), realtime.topic() to anon, authenticated;
grant select, insert on realtime.messages to authenticated;

insert into auth.users (id) values
  ('00000000-0000-4000-8000-000000000001'), -- trusted moderator
  ('00000000-0000-4000-8000-000000000002'), -- active member
  ('00000000-0000-4000-8000-000000000003'), -- second reporter
  ('00000000-0000-4000-8000-000000000004'), -- muted member
  ('00000000-0000-4000-8000-000000000005'); -- banned member

\ir ../supabase/migrations/20261215190000_community_core.sql
\ir ../supabase/migrations/20261217160000_community_rls_hardening.sql
\ir ../supabase/migrations/20261217170000_community_realtime_replay_rls.sql
\ir ../supabase/migrations/20261224120000_community_message_translations.sql

begin;
set local role authenticated;

-- Only a trusted app_metadata claim may create rooms.
select set_config(
  'request.jwt.claim.sub',
  '00000000-0000-4000-8000-000000000001',
  true
);
select set_config(
  'request.jwt.claims',
  '{"app_metadata":{"community_role":"admin"}}',
  true
);

insert into public.community_rooms (slug, title, visibility, created_by)
values ('public-ci-room', 'Public CI Room', 'public', auth.uid())
returning id as public_room_id
\gset

insert into public.community_rooms (slug, title, visibility, created_by)
values ('private-ci-room', 'Private CI Room', 'private', auth.uid())
returning id as private_room_id
\gset

insert into public.community_room_members (room_id, user_id, role, status)
values
  (:'public_room_id'::uuid, '00000000-0000-4000-8000-000000000002', 'member', 'active'),
  (:'public_room_id'::uuid, '00000000-0000-4000-8000-000000000004', 'member', 'muted'),
  (:'public_room_id'::uuid, '00000000-0000-4000-8000-000000000005', 'member', 'banned');

select set_config('community.test_public_room_id', :'public_room_id', true);
select set_config('community.test_private_room_id', :'private_room_id', true);

-- A user-editable user_metadata claim must not confer moderator authority.
select set_config(
  'request.jwt.claim.sub',
  '00000000-0000-4000-8000-000000000002',
  true
);
select set_config(
  'request.jwt.claims',
  '{"app_metadata":{},"user_metadata":{"community_role":"admin"}}',
  true
);

do $test$
begin
  if public.community_is_moderator() then
    raise exception 'user_metadata unexpectedly granted moderator authority';
  end if;

  begin
    insert into public.community_rooms (slug, title, created_by)
    values ('forged-admin-room', 'Must not be created', auth.uid());
    raise exception 'non-moderator unexpectedly created a room';
  exception
    when insufficient_privilege then null;
  end;
end;
$test$;

-- Restore a normal member token.
select set_config('request.jwt.claims', '{"app_metadata":{}}', true);

-- Realtime Broadcast/Replay is allowed only on the active public-room topic.
select set_config(
  'realtime.topic',
  'community:room:' || current_setting('community.test_public_room_id'),
  true
);

insert into realtime.messages (topic, extension, payload)
values (
  current_setting('realtime.topic'),
  'broadcast',
  '{"event":"community-test","body":"ephemeral broadcast"}'::jsonb
);

insert into realtime.messages (topic, extension, payload)
values (
  current_setting('realtime.topic'),
  'persistence',
  '{"event":"community-test","body":"persisted replay"}'::jsonb
);

do $test$
begin
  if (select count(*) from realtime.messages
      where topic = current_setting('realtime.topic')
        and extension = 'broadcast') <> 1 then
    raise exception 'active member could not read the authorized room broadcast';
  end if;
end;
$test$;

-- A non-member cannot read or persist on a private-room topic.
select set_config(
  'realtime.topic',
  'community:room:' || current_setting('community.test_private_room_id'),
  true
);

do $test$
begin
  if (select count(*) from realtime.messages
      where topic = current_setting('realtime.topic')) <> 0 then
    raise exception 'non-member could read private-room Realtime messages';
  end if;

  begin
    insert into realtime.messages (topic, extension, payload)
    values (
      current_setting('realtime.topic'),
      'persistence',
      '{"event":"forbidden"}'::jsonb
    );
    raise exception 'non-member unexpectedly persisted a private-room message';
  exception
    when insufficient_privilege then null;
  end;
end;
$test$;

-- A muted member may read but may not broadcast or persist.
select set_config(
  'request.jwt.claim.sub',
  '00000000-0000-4000-8000-000000000004',
  true
);
select set_config(
  'realtime.topic',
  'community:room:' || current_setting('community.test_public_room_id'),
  true
);

do $test$
begin
  if (select count(*) from realtime.messages
      where topic = current_setting('realtime.topic')
        and extension = 'broadcast') <> 1 then
    raise exception 'muted member lost Realtime read access';
  end if;

  begin
    insert into realtime.messages (topic, extension, payload)
    values (
      current_setting('realtime.topic'),
      'broadcast',
      '{"event":"forbidden"}'::jsonb
    );
    raise exception 'muted member unexpectedly broadcast a message';
  exception
    when insufficient_privilege then null;
  end;
end;
$test$;

-- A banned member cannot read, broadcast or persist, even in a public room.
select set_config(
  'request.jwt.claim.sub',
  '00000000-0000-4000-8000-000000000005',
  true
);

do $test$
begin
  if (select count(*) from realtime.messages
      where topic = current_setting('realtime.topic')) <> 0 then
    raise exception 'banned member received Realtime messages';
  end if;

  begin
    insert into realtime.messages (topic, extension, payload)
    values (
      current_setting('realtime.topic'),
      'persistence',
      '{"event":"forbidden"}'::jsonb
    );
    raise exception 'banned member unexpectedly persisted a message';
  exception
    when insufficient_privilege then null;
  end;
end;
$test$;

-- Restore the normal member identity for the remaining Community tests.
select set_config(
  'request.jwt.claim.sub',
  '00000000-0000-4000-8000-000000000002',
  true
);
select set_config('request.jwt.claims', '{"app_metadata":{}}', true);

do $test$
declare
  v_public uuid := current_setting('community.test_public_room_id')::uuid;
  v_private uuid := current_setting('community.test_private_room_id')::uuid;
begin
  if (select count(*) from public.community_rooms where id = v_public) <> 1 then
    raise exception 'active member cannot see public room';
  end if;

  if (select count(*) from public.community_rooms where id = v_private) <> 0 then
    raise exception 'non-member can see private room';
  end if;

  begin
    insert into public.community_room_members (room_id, user_id, role, status)
    values (v_private, auth.uid(), 'member', 'active');
    raise exception 'self-join into a private room unexpectedly succeeded';
  exception
    when insufficient_privilege then null;
  end;
end;
$test$;

insert into public.community_messages (room_id, author_id, original_body, original_locale, translation_consent)
values (
  current_setting('community.test_public_room_id')::uuid,
  auth.uid(),
  'Original message from active member',
  'en',
  true
)
returning id as message_id
\gset

select set_config('community.test_message_id', :'message_id', true);

-- Seed the derived translation as the trusted database owner; normal client
-- roles receive SELECT only. Original message bytes remain canonical.
reset role;
insert into public.community_message_translations (
  message_id, source_locale, target_locale, source_body_sha256,
  translated_body, translation_status, provider_key, model_id, prompt_version
) values (
  current_setting('community.test_message_id')::uuid,
  'en', 'ar', repeat('a', 64),
  'الرسالة الأصلية من عضو نشط',
  'ready', 'local', 'ci-fixture', 'translation-fixture-v1'
);

insert into public.community_message_translations (
  message_id, source_locale, target_locale, source_body_sha256,
  translated_body, translation_status, provider_key, model_id, prompt_version
) values (
  current_setting('community.test_message_id')::uuid,
  'en', 'fr', repeat('e', 64),
  'Traduction en attente de revue',
  'needs_review', 'local', 'ci-fixture', 'translation-fixture-v1'
);

insert into public.community_messages (
  room_id, author_id, original_body, original_locale, translation_consent
) values (
  current_setting('community.test_public_room_id')::uuid,
  '00000000-0000-4000-8000-000000000002',
  'No translation consent',
  'en',
  false
)
returning id as no_consent_message_id
\gset
select set_config('community.test_no_consent_message_id', :'no_consent_message_id', true);

insert into public.community_message_translations (
  message_id, source_locale, target_locale, source_body_sha256,
  translated_body, translation_status, provider_key, model_id, prompt_version
) values (
  current_setting('community.test_no_consent_message_id')::uuid,
  'en', 'ar', repeat('b', 64),
  'يجب ألا تظهر هذه الترجمة',
  'ready', 'local', 'ci-fixture', 'translation-fixture-v1'
);

insert into public.community_messages (
  room_id, author_id, original_body, original_locale, translation_consent
) values (
  current_setting('community.test_private_room_id')::uuid,
  '00000000-0000-4000-8000-000000000001',
  'Private room source message',
  'en',
  true
)
returning id as private_message_id
\gset
select set_config('community.test_private_message_id', :'private_message_id', true);

insert into public.community_message_translations (
  message_id, source_locale, target_locale, source_body_sha256,
  translated_body, translation_status, provider_key, model_id, prompt_version
) values (
  current_setting('community.test_private_message_id')::uuid,
  'en', 'ar', repeat('d', 64),
  'رسالة غرفة خاصة',
  'ready', 'local', 'ci-fixture', 'translation-fixture-v1'
);

set local role authenticated;
select set_config(
  'request.jwt.claim.sub',
  '00000000-0000-4000-8000-000000000002',
  true
);
select set_config('request.jwt.claims', '{"app_metadata":{}}', true);

do $test$
declare
  v_message uuid := current_setting('community.test_message_id')::uuid;
  v_hidden_consent_message uuid := current_setting('community.test_no_consent_message_id')::uuid;
begin
  if (select count(*) from public.community_message_translations where message_id = v_message and target_locale = 'ar') <> 1 then
    raise exception 'active member cannot read a consented translation in a readable room';
  end if;

  if (select count(*) from public.community_message_translations where message_id = v_hidden_consent_message) <> 0 then
    raise exception 'translation was visible without original-message consent';
  end if;

  if (select count(*) from public.community_message_translations
      where message_id = v_message and target_locale = 'fr') <> 0 then
    raise exception 'member can read a translation that still needs moderator review';
  end if;

  if (select original_body from public.community_messages where id = v_message) <> 'Original message from active member' then
    raise exception 'translation replaced or mutated the canonical original';
  end if;

  begin
    insert into public.community_message_translations (
      message_id, source_locale, target_locale, source_body_sha256,
      translated_body, translation_status, provider_key, model_id, prompt_version
    ) values (
      v_message, 'en', 'fr', repeat('c', 64),
      'Original message from active member', 'ready', 'local', 'client-fixture', 'translation-fixture-v1'
    );
    raise exception 'authenticated client unexpectedly created a translation row';
  exception
    when insufficient_privilege then null;
  end;
end;
$test$;

-- A different room non-member cannot read the translation even when the source
-- message has consented and the translation row exists.
select set_config(
  'request.jwt.claim.sub',
  '00000000-0000-4000-8000-000000000003',
  true
);
do $test$
begin
  if (select count(*) from public.community_message_translations
      where message_id = current_setting('community.test_private_message_id')::uuid) <> 0 then
    raise exception 'non-member read a translation from a private room';
  end if;
end;
$test$;

select set_config(
  'request.jwt.claim.sub',
  '00000000-0000-4000-8000-000000000002',
  true
);

-- Original messages cannot be updated by client roles.
do $test$
declare
  v_message uuid := current_setting('community.test_message_id')::uuid;
begin
  begin
    update public.community_messages
      set original_body = 'tampered'
      where id = v_message;
    raise exception 'client unexpectedly updated an original message';
  exception
    when insufficient_privilege then null;
  end;
end;
$test$;

-- Another user can report a visible public message, but cannot read another user's report.
select set_config(
  'request.jwt.claim.sub',
  '00000000-0000-4000-8000-000000000003',
  true
);
insert into public.community_room_members (room_id, user_id, role, status)
values (
  current_setting('community.test_public_room_id')::uuid,
  auth.uid(),
  'member',
  'active'
);
insert into public.community_reports (message_id, reporter_id, reason, details)
values (
  current_setting('community.test_message_id')::uuid,
  auth.uid(),
  'spam',
  'CI privacy test'
);

do $test$
begin
  if (select count(*) from public.community_reports) <> 1 then
    raise exception 'reporter cannot read their own report';
  end if;
end;
$test$;

select set_config(
  'request.jwt.claim.sub',
  '00000000-0000-4000-8000-000000000002',
  true
);
do $test$
begin
  if (select count(*) from public.community_reports) <> 0 then
    raise exception 'non-reporter can read a private report';
  end if;
end;
$test$;

-- Muted members retain read access but cannot post.
select set_config(
  'request.jwt.claim.sub',
  '00000000-0000-4000-8000-000000000004',
  true
);
do $test$
declare
  v_room uuid := current_setting('community.test_public_room_id')::uuid;
begin
  if (select count(*) from public.community_rooms where id = v_room) <> 1 then
    raise exception 'muted member should retain room read access';
  end if;

  begin
    insert into public.community_messages (room_id, author_id, original_body)
    values (v_room, auth.uid(), 'Muted post must be denied');
    raise exception 'muted member unexpectedly posted';
  exception
    when insufficient_privilege then null;
  end;
end;
$test$;

-- Banned members cannot see a public room or its messages.
select set_config(
  'request.jwt.claim.sub',
  '00000000-0000-4000-8000-000000000005',
  true
);
do $test$
declare
  v_room uuid := current_setting('community.test_public_room_id')::uuid;
begin
  if (select count(*) from public.community_rooms where id = v_room) <> 0 then
    raise exception 'banned member can still see the public room';
  end if;

  if (select count(*) from public.community_messages) <> 0 then
    raise exception 'banned member can still read room messages';
  end if;
end;
$test$;

-- A moderator can update member sanctions and use the audited moderation function.
select set_config(
  'request.jwt.claim.sub',
  '00000000-0000-4000-8000-000000000001',
  true
);
do $test$
begin
  if (select count(*) from public.community_message_translations
      where message_id = current_setting('community.test_message_id')::uuid
        and target_locale = 'fr') <> 1 then
    raise exception 'trusted moderator cannot read a translation awaiting review';
  end if;
end;
$test$;


select set_config(
  'request.jwt.claims',
  '{"app_metadata":{"community_role":"admin"}}',
  true
);

update public.community_room_members
set status = 'banned'
where room_id = current_setting('community.test_public_room_id')::uuid
  and user_id = '00000000-0000-4000-8000-000000000003';

update public.community_reports
set status = 'resolved'
where message_id = current_setting('community.test_message_id')::uuid;

select public.community_moderate_message(
  current_setting('community.test_message_id')::uuid,
  'hide',
  'CI moderation audit test'
);

-- A NULL action must be rejected rather than falling through to "remove".
do $test$
declare
  v_message uuid := current_setting('community.test_message_id')::uuid;
begin
  begin
    perform public.community_moderate_message(
      v_message,
      null,
      'NULL action must be rejected'
    );
    raise exception 'NULL moderation action unexpectedly succeeded';
  exception
    when invalid_parameter_value then null;
  end;

  if (
    select moderation_status
    from public.community_messages
    where id = v_message
  ) <> 'hidden' then
    raise exception 'NULL moderation action changed the hidden message state';
  end if;

  if exists (
    select 1
    from public.community_moderation_events
    where message_id = v_message and action = 'remove'
  ) then
    raise exception 'NULL moderation action was incorrectly recorded as remove';
  end if;
end;
$test$;

do $test$
declare
  v_message uuid := current_setting('community.test_message_id')::uuid;
begin
  if (select count(*) from public.community_reports where status = 'resolved') <> 1 then
    raise exception 'moderator cannot update report status';
  end if;

  if (
    select count(*)
    from public.community_moderation_events
    where message_id = v_message and action = 'hide'
  ) <> 1 then
    raise exception 'moderation action was not recorded in audit table';
  end if;

  begin
    insert into public.community_moderation_events (
      message_id, room_id, actor_id, action, reason
    )
    values (
      v_message,
      current_setting('community.test_public_room_id')::uuid,
      auth.uid(),
      'restore',
      'Direct client insert must fail'
    );
    raise exception 'client unexpectedly inserted an audit event directly';
  exception
    when insufficient_privilege then null;
  end;
end;
$test$;

-- Anonymous users have no table-level access at all.
set local role anon;
do $test$
begin
  begin
    perform count(*) from public.community_rooms;
    raise exception 'anon unexpectedly read community rooms';
  exception
    when insufficient_privilege then null;
  end;
end;
$test$;

rollback;
