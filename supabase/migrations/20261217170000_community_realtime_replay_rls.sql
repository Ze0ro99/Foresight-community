-- Supabase Realtime Broadcast and Replay authorization for Community rooms.
-- This only scopes private community:room:<uuid> topics. It does not alter
-- global Realtime settings or enable public channels.
-- Replay remains dormant until the separate Pi identity bridge is deployed.

create or replace function private.community_realtime_room_id()
returns uuid
language sql
stable
security invoker
set search_path = ''
as $function$
  select case
    when (select realtime.topic()) ~
      '^community:room:[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-8][0-9a-fA-F]{3}-[89aAbB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$'
    then substring(
      (select realtime.topic())
      from '^community:room:([0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-8][0-9a-fA-F]{3}-[89aAbB][0-9a-fA-F]{3}-[0-9a-fA-F]{12})$'
    )::uuid
    else null::uuid
  end;
$function$;

revoke all on function private.community_realtime_room_id() from public, anon;
grant execute on function private.community_realtime_room_id() to authenticated;

create policy community_realtime_read_broadcast
  on realtime.messages for select to authenticated
  using (
    extension = 'broadcast'
    and topic = (select realtime.topic())
    and (
      select private.community_can_read_room(
        (select private.community_realtime_room_id())
      )
    )
  );

create policy community_realtime_insert_broadcast_and_persistence
  on realtime.messages for insert to authenticated
  with check (
    extension in ('broadcast', 'persistence')
    and topic = (select realtime.topic())
    and (
      select private.community_can_post(
        (select private.community_realtime_room_id())
      )
    )
  );
