-- Community RLS hardening follow-up.
-- Keep privileged predicate helpers outside the exposed public API schema.
-- Public moderation remains a SECURITY INVOKER RPC that performs its checks
-- inside a narrowly scoped private SECURITY DEFINER function.

create schema if not exists private;
grant usage on schema private to authenticated;

drop policy if exists community_rooms_read on public.community_rooms;
drop policy if exists community_rooms_moderator_insert on public.community_rooms;
drop policy if exists community_rooms_moderator_update on public.community_rooms;
drop policy if exists community_members_read on public.community_room_members;
drop policy if exists community_members_join_public_room on public.community_room_members;
drop policy if exists community_members_moderator_invite on public.community_room_members;
drop policy if exists community_members_moderator_update on public.community_room_members;
drop policy if exists community_members_leave on public.community_room_members;
drop policy if exists community_messages_read on public.community_messages;
drop policy if exists community_messages_create on public.community_messages;
drop policy if exists community_reports_read on public.community_reports;
drop policy if exists community_reports_create on public.community_reports;
drop policy if exists community_reports_moderator_update on public.community_reports;
drop policy if exists community_moderation_events_read on public.community_moderation_events;

drop function if exists public.community_is_room_member(uuid);
drop function if exists public.community_can_read_room(uuid);
drop function if exists public.community_can_post(uuid);
drop function if exists public.community_is_moderator();
drop function if exists public.community_moderate_message(uuid, text, text);

create or replace function private.community_is_moderator()
returns boolean
language sql
stable
security definer
set search_path = ''
as $function$
  select coalesce(
    ((select auth.jwt()) -> 'app_metadata' ->> 'community_role') in ('moderator', 'admin'),
    false
  );
$function$;

create or replace function private.community_is_room_member(_room_id uuid)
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
      and m.user_id = (select auth.uid())
      and m.status in ('active', 'muted')
  );
$function$;

create or replace function private.community_can_read_room(_room_id uuid)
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
          and blocked.user_id = (select auth.uid())
          and blocked.status = 'banned'
      )
      and (
        (r.visibility = 'public' and r.status in ('open', 'locked'))
        or private.community_is_room_member(r.id)
      )
  );
$function$;

create or replace function private.community_can_post(_room_id uuid)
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
        private.community_is_moderator()
        or exists (
          select 1
          from public.community_room_members as m
          where m.room_id = r.id
            and m.user_id = (select auth.uid())
            and m.status = 'active'
        )
      )
  );
$function$;

create or replace function private.community_moderate_message_core(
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
  v_actor_id uuid;
  v_status text;
begin
  v_actor_id := (select auth.uid());
  if v_actor_id is null or not private.community_is_moderator() then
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
    _message_id, v_room_id, v_actor_id, _action, left(coalesce(_reason, ''), 500)
  );
end;
$function$;

-- Revoke public API execution by default; the authenticated role receives
-- only the exact private helper execution needed by its RLS policy expressions.
revoke all on function private.community_is_moderator() from public, anon;
revoke all on function private.community_is_room_member(uuid) from public, anon;
revoke all on function private.community_can_read_room(uuid) from public, anon;
revoke all on function private.community_can_post(uuid) from public, anon;
revoke all on function private.community_moderate_message_core(uuid, text, text) from public, anon;
grant execute on function private.community_is_moderator() to authenticated;
grant execute on function private.community_is_room_member(uuid) to authenticated;
grant execute on function private.community_can_read_room(uuid) to authenticated;
grant execute on function private.community_can_post(uuid) to authenticated;
grant execute on function private.community_moderate_message_core(uuid, text, text) to authenticated;

-- Safe invoker wrappers preserve the small app-facing contract without
-- exposing SECURITY DEFINER functions through /rest/v1/rpc.
create or replace function public.community_is_moderator()
returns boolean
language sql
stable
security invoker
set search_path = ''
as $function$
  select private.community_is_moderator();
$function$;

create or replace function public.community_moderate_message(
  _message_id uuid,
  _action text,
  _reason text default ''
)
returns void
language plpgsql
security invoker
set search_path = ''
as $function$
begin
  perform private.community_moderate_message_core(_message_id, _action, _reason);
end;
$function$;

revoke all on function public.community_is_moderator() from public, anon;
revoke all on function public.community_moderate_message(uuid, text, text) from public, anon;
grant execute on function public.community_is_moderator() to authenticated;
grant execute on function public.community_moderate_message(uuid, text, text) to authenticated;

create policy community_rooms_read
  on public.community_rooms for select to authenticated
  using (
    (select private.community_can_read_room(id))
    or (select private.community_is_moderator())
  );

create policy community_rooms_moderator_insert
  on public.community_rooms for insert to authenticated
  with check (
    (select private.community_is_moderator())
    and created_by = (select auth.uid())
  );

create policy community_rooms_moderator_update
  on public.community_rooms for update to authenticated
  using ((select private.community_is_moderator()))
  with check ((select private.community_is_moderator()));

create policy community_members_read
  on public.community_room_members for select to authenticated
  using (
    user_id = (select auth.uid())
    or (select private.community_is_moderator())
  );

-- Combine public self-join and moderator invite into one permissive INSERT policy.
create policy community_members_insert
  on public.community_room_members for insert to authenticated
  with check (
    (
      user_id = (select auth.uid())
      and role = 'member'
      and status = 'active'
      and exists (
        select 1 from public.community_rooms as r
        where r.id = room_id
          and r.visibility = 'public'
          and r.status = 'open'
      )
    )
    or (select private.community_is_moderator())
  );

create policy community_members_moderator_update
  on public.community_room_members for update to authenticated
  using ((select private.community_is_moderator()))
  with check ((select private.community_is_moderator()));

create policy community_members_leave
  on public.community_room_members for delete to authenticated
  using (
    (
      user_id = (select auth.uid())
      and role = 'member'
      and status <> 'banned'
    )
    or (select private.community_is_moderator())
  );

create policy community_messages_read
  on public.community_messages for select to authenticated
  using (
    (
      moderation_status = 'visible'
      and (select private.community_can_read_room(room_id))
    )
    or (select private.community_is_moderator())
  );

create policy community_messages_create
  on public.community_messages for insert to authenticated
  with check (
    author_id = (select auth.uid())
    and (select private.community_can_post(room_id))
  );

create policy community_reports_read
  on public.community_reports for select to authenticated
  using (
    reporter_id = (select auth.uid())
    or (select private.community_is_moderator())
  );

create policy community_reports_create
  on public.community_reports for insert to authenticated
  with check (
    reporter_id = (select auth.uid())
    and exists (
      select 1
      from public.community_messages as m
      where m.id = message_id
        and private.community_can_read_room(m.room_id)
    )
  );

create policy community_reports_moderator_update
  on public.community_reports for update to authenticated
  using ((select private.community_is_moderator()))
  with check ((select private.community_is_moderator()));

create policy community_moderation_events_read
  on public.community_moderation_events for select to authenticated
  using ((select private.community_is_moderator()));
