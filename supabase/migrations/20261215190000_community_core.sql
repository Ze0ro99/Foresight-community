-- Foresight Community core schema (Phase 1).
-- This migration is intentionally isolated in this portal repository.
-- Apply only to a dedicated Community development project after review.
-- It is NOT applied to Foresight Mainnet Supabase by this change.

create table public.community_rooms (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique
    check (slug ~ '^[a-z0-9][a-z0-9-]{1,62}$'),
  title text not null check (char_length(btrim(title)) between 2 and 100),
  description text not null default ''
    check (char_length(description) <= 500),
  visibility text not null default 'public'
    check (visibility in ('public', 'private')),
  status text not null default 'open'
    check (status in ('open', 'locked', 'archived')),
  created_by uuid not null references auth.users(id) on delete restrict,
  created_at timestamptz not null default now()
);

create index community_rooms_directory_idx
  on public.community_rooms (visibility, status, created_at desc);

create table public.community_room_members (
  room_id uuid not null references public.community_rooms(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  role text not null default 'member'
    check (role in ('owner', 'moderator', 'member')),
  status text not null default 'active'
    check (status in ('invited', 'active', 'muted', 'banned')),
  joined_at timestamptz not null default now(),
  primary key (room_id, user_id)
);

create index community_room_members_user_idx
  on public.community_room_members (user_id, status);

create table public.community_messages (
  id uuid primary key default gen_random_uuid(),
  room_id uuid not null references public.community_rooms(id) on delete cascade,
  author_id uuid not null references auth.users(id) on delete restrict,
  original_body text not null
    check (char_length(btrim(original_body)) between 1 and 8000),
  original_locale text not null default 'und'
    check (original_locale = 'und' or original_locale ~ '^[A-Za-z]{2,3}(-[A-Za-z0-9]{2,8})*$'),
  translation_consent boolean not null default false,
  moderation_status text not null default 'visible'
    check (moderation_status in ('visible', 'hidden', 'removed')),
  created_at timestamptz not null default now()
);

create index community_messages_room_created_idx
  on public.community_messages (room_id, created_at desc);

create table public.community_reports (
  id uuid primary key default gen_random_uuid(),
  message_id uuid not null references public.community_messages(id) on delete cascade,
  reporter_id uuid not null references auth.users(id) on delete restrict,
  reason text not null
    check (reason in ('spam', 'harassment', 'hate', 'sexual_content', 'violence', 'fraud', 'other')),
  details text not null default '' check (char_length(details) <= 1000),
  status text not null default 'open'
    check (status in ('open', 'in_review', 'resolved', 'dismissed')),
  created_at timestamptz not null default now(),
  unique (message_id, reporter_id)
);

create index community_reports_queue_idx
  on public.community_reports (status, created_at asc);

create table public.community_moderation_events (
  id uuid primary key default gen_random_uuid(),
  message_id uuid not null references public.community_messages(id) on delete restrict,
  room_id uuid not null references public.community_rooms(id) on delete restrict,
  actor_id uuid not null references auth.users(id) on delete restrict,
  action text not null check (action in ('hide', 'restore', 'remove')),
  reason text not null default '' check (char_length(reason) <= 500),
  created_at timestamptz not null default now()
);

create index community_moderation_events_message_idx
  on public.community_moderation_events (message_id, created_at desc);

-- Moderator authority is sourced only from trusted app_metadata JWT claims.
-- Users cannot grant themselves this claim through user-editable metadata.
create or replace function public.community_is_moderator()
returns boolean
language sql
stable
security definer
set search_path = ''
as $function$
  select coalesce(
    (auth.jwt() -> 'app_metadata' ->> 'community_role') in ('moderator', 'admin'),
    false
  );
$function$;

create or replace function public.community_is_room_member(_room_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $function$
  select exists (
    select 1
    from public.community_room_members as m
    where m.room_id = _room_id
      and m.user_id = auth.uid()
      and m.status in ('active', 'muted')
  );
$function$;

create or replace function public.community_can_read_room(_room_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $function$
  select exists (
    select 1
    from public.community_rooms as r
    where r.id = _room_id
      and r.status <> 'archived'
      and not exists (
        select 1
        from public.community_room_members as blocked
        where blocked.room_id = r.id
          and blocked.user_id = auth.uid()
          and blocked.status = 'banned'
      )
      and (
        (r.visibility = 'public' and r.status in ('open', 'locked'))
        or public.community_is_room_member(r.id)
      )
  );
$function$;

create or replace function public.community_can_post(_room_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $function$
  select exists (
    select 1
    from public.community_rooms as r
    where r.id = _room_id
      and r.status = 'open'
      and (
        public.community_is_moderator()
        or exists (
          select 1
          from public.community_room_members as m
          where m.room_id = r.id
            and m.user_id = auth.uid()
            and m.status = 'active'
        )
      )
  );
$function$;

create or replace function public.community_moderate_message(
  _message_id uuid,
  _action text,
  _reason text default ''
)
returns void
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_room_id uuid;
  v_status text;
begin
  if auth.uid() is null or not public.community_is_moderator() then
    raise exception 'moderator access required' using errcode = '42501';
  end if;

  if _action is null or _action not in ('hide', 'restore', 'remove') then
    raise exception 'unsupported moderation action' using errcode = '22023';
  end if;

  select m.room_id
    into v_room_id
  from public.community_messages as m
  where m.id = _message_id
  for update;

  if v_room_id is null then
    raise exception 'message not found' using errcode = 'P0002';
  end if;

  v_status := case _action
    when 'hide' then 'hidden'
    when 'restore' then 'visible'
    else 'removed'
  end;

  update public.community_messages
    set moderation_status = v_status
    where id = _message_id;

  insert into public.community_moderation_events (
    message_id, room_id, actor_id, action, reason
  ) values (
    _message_id, v_room_id, auth.uid(), _action, left(coalesce(_reason, ''), 500)
  );
end;
$function$;

alter table public.community_rooms enable row level security;
alter table public.community_room_members enable row level security;
alter table public.community_messages enable row level security;
alter table public.community_reports enable row level security;
alter table public.community_moderation_events enable row level security;

revoke all on table
  public.community_rooms,
  public.community_room_members,
  public.community_messages,
  public.community_reports,
  public.community_moderation_events
from anon, authenticated;

grant select on public.community_rooms to authenticated;
grant insert (slug, title, description, visibility, status, created_by)
  on public.community_rooms to authenticated;
grant update (title, description, visibility, status)
  on public.community_rooms to authenticated;

grant select, delete on public.community_room_members to authenticated;
grant insert (room_id, user_id, role, status)
  on public.community_room_members to authenticated;
grant update (role, status)
  on public.community_room_members to authenticated;
grant select on public.community_messages to authenticated;
grant insert (room_id, author_id, original_body, original_locale, translation_consent)
  on public.community_messages to authenticated;
grant select on public.community_reports to authenticated;
grant insert (message_id, reporter_id, reason, details)
  on public.community_reports to authenticated;
grant update (status) on public.community_reports to authenticated;
grant select on public.community_moderation_events to authenticated;

revoke all on function public.community_is_moderator() from public, anon;
revoke all on function public.community_is_room_member(uuid) from public, anon;
revoke all on function public.community_can_read_room(uuid) from public, anon;
revoke all on function public.community_can_post(uuid) from public, anon;
revoke all on function public.community_moderate_message(uuid, text, text) from public, anon;

grant execute on function public.community_is_moderator() to authenticated;
grant execute on function public.community_is_room_member(uuid) to authenticated;
grant execute on function public.community_can_read_room(uuid) to authenticated;
grant execute on function public.community_can_post(uuid) to authenticated;
grant execute on function public.community_moderate_message(uuid, text, text) to authenticated;

create policy community_rooms_read
  on public.community_rooms for select to authenticated
  using (
    public.community_can_read_room(id)
    or public.community_is_moderator()
  );

create policy community_rooms_moderator_insert
  on public.community_rooms for insert to authenticated
  with check (public.community_is_moderator() and created_by = auth.uid());

create policy community_rooms_moderator_update
  on public.community_rooms for update to authenticated
  using (public.community_is_moderator())
  with check (public.community_is_moderator());

create policy community_members_read
  on public.community_room_members for select to authenticated
  using (
    user_id = auth.uid()
    or public.community_is_moderator()
  );

create policy community_members_join_public_room
  on public.community_room_members for insert to authenticated
  with check (
    user_id = auth.uid()
    and role = 'member'
    and status = 'active'
    and exists (
      select 1 from public.community_rooms as r
      where r.id = room_id
        and r.visibility = 'public'
        and r.status = 'open'
    )
  );

create policy community_members_moderator_invite
  on public.community_room_members for insert to authenticated
  with check (public.community_is_moderator());

create policy community_members_moderator_update
  on public.community_room_members for update to authenticated
  using (public.community_is_moderator())
  with check (public.community_is_moderator());

create policy community_members_leave
  on public.community_room_members for delete to authenticated
  using (
    (user_id = auth.uid() and role = 'member' and status <> 'banned')
    or public.community_is_moderator()
  );

create policy community_messages_read
  on public.community_messages for select to authenticated
  using (
    (moderation_status = 'visible' and public.community_can_read_room(room_id))
    or public.community_is_moderator()
  );

create policy community_messages_create
  on public.community_messages for insert to authenticated
  with check (
    author_id = auth.uid()
    and public.community_can_post(room_id)
  );

create policy community_reports_read
  on public.community_reports for select to authenticated
  using (reporter_id = auth.uid() or public.community_is_moderator());

create policy community_reports_create
  on public.community_reports for insert to authenticated
  with check (
    reporter_id = auth.uid()
    and exists (
      select 1
      from public.community_messages as m
      where m.id = message_id
        and public.community_can_read_room(m.room_id)
    )
  );

create policy community_reports_moderator_update
  on public.community_reports for update to authenticated
  using (public.community_is_moderator())
  with check (public.community_is_moderator());

create policy community_moderation_events_read
  on public.community_moderation_events for select to authenticated
  using (public.community_is_moderator());

comment on table public.community_messages is
  'Append-only original messages. Translation variants must live separately and require explicit message-level consent.';
comment on table public.community_reports is
  'Private user reports. Report details are visible only to the reporter and trusted moderators.';
comment on table public.community_moderation_events is
  'Append-only moderation audit trail. Mutations are performed through community_moderate_message().';
comment on function public.community_moderate_message(uuid, text, text) is
  'Trusted moderator action with an immutable audit event; never expose this as an unauthenticated endpoint.';
