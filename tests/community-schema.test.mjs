import test from "node:test";
import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";

const migration = await readFile(
  new URL("../supabase/migrations/20261215190000_community_core.sql", import.meta.url),
  "utf8"
);

const tables = [
  "community_rooms",
  "community_room_members",
  "community_messages",
  "community_reports",
  "community_moderation_events"
];

test("every community table enables row-level security", () => {
  for (const table of tables) {
    assert.ok(
      migration.includes("alter table public." + table + " enable row level security"),
      table + " must have RLS enabled"
    );
  }
});

test("anonymous access is revoked and authenticated access is explicitly granted", () => {
  assert.ok(migration.includes("revoke all on table"));
  assert.ok(migration.includes("from anon, authenticated"));
  assert.ok(migration.includes("grant select on public.community_rooms to authenticated"));
  assert.ok(migration.includes("grant insert (slug, title, description, visibility, status, created_by)"));
  assert.ok(!migration.toLowerCase().includes("grant all"));
  assert.ok(!migration.toLowerCase().includes(" to anon"));
});

test("message originals are append-only for client roles", () => {
  assert.ok(migration.includes(
    "grant insert (room_id, author_id, original_body, original_locale, translation_consent)"
  ));
  assert.ok(migration.includes("grant select on public.community_messages to authenticated"));
  assert.ok(!migration.includes("grant update on public.community_messages"));
  assert.ok(!migration.includes("grant delete on public.community_messages"));
  assert.ok(migration.includes("original_body text not null"));
  assert.ok(migration.includes("translation_consent boolean not null default false"));
});

test("only trusted app metadata grants moderator authority", () => {
  assert.ok(migration.includes("auth.jwt() -> 'app_metadata' ->> 'community_role'"));
  assert.ok(!migration.includes("user_metadata"));
  assert.ok(migration.includes(
    "revoke all on function public.community_moderate_message(uuid, text, text) from public, anon"
  ));
  assert.ok(migration.includes(
    "grant execute on function public.community_moderate_message(uuid, text, text) to authenticated"
  ));
});

test("self-join is restricted to active public rooms and member role", () => {
  assert.ok(migration.includes("create policy community_members_join_public_room"));
  assert.ok(migration.includes("user_id = auth.uid()"));
  assert.ok(migration.includes("role = 'member'"));
  assert.ok(migration.includes("status = 'active'"));
  assert.ok(migration.includes("r.visibility = 'public'"));
  assert.ok(migration.includes("r.status = 'open'"));
});

test("reports are private, deduplicated per message, and moderator-updated only", () => {
  assert.ok(migration.includes("unique (message_id, reporter_id)"));
  assert.ok(migration.includes(
    "using (reporter_id = auth.uid() or public.community_is_moderator())"
  ));
  assert.ok(migration.includes("grant insert (message_id, reporter_id, reason, details)"));
  assert.ok(migration.includes("grant update (status) on public.community_reports to authenticated"));
});

test("moderation actions are audited, allowlisted and reject NULL", () => {
  assert.ok(migration.includes("action in ('hide', 'restore', 'remove')"));
  assert.ok(migration.includes("if _action is null or _action not in ('hide', 'restore', 'remove') then"));
  assert.ok(migration.includes("insert into public.community_moderation_events"));
  assert.ok(migration.includes("actor_id, action, reason"));
});


test("security-definer functions pin an empty search path", () => {
  const occurrences = migration.split("set search_path = ''").length - 1;
  assert.equal(occurrences, 5, "all five privileged functions must pin search_path");
});

test("room membership roster is private by default", () => {
  assert.ok(migration.includes("create policy community_members_read"));
  assert.ok(migration.includes("user_id = auth.uid()"));
  assert.ok(!migration.includes("or public.community_is_room_member(room_id)"));
});


test("banned members lose visibility even in public rooms", () => {
  assert.ok(migration.includes("blocked.status = 'banned'"));
  assert.ok(migration.includes("public.community_can_read_room(id)"));
});

test("only moderators can mute, ban or change a member role", () => {
  assert.ok(migration.includes("grant update (role, status)"));
  assert.ok(migration.includes("create policy community_members_moderator_update"));
  assert.ok(migration.includes("using (public.community_is_moderator())"));
  assert.ok(migration.includes("with check (public.community_is_moderator())"));
});

test("the database migration does not enable payments, payouts, wallet or voice features", () => {
  const disabledFeatures = ["service_role", "wallet", "stellar", "payout", "voice", "payment"];
  for (const feature of disabledFeatures) {
    assert.ok(!migration.toLowerCase().includes(feature), feature + " must remain outside this migration");
  }
});

const hardening = await readFile(
  new URL("../supabase/migrations/20261217160000_community_rls_hardening.sql", import.meta.url),
  "utf8"
);

test("privileged row-access helpers stay outside the exposed public API schema", () => {
  for (const name of [
    "community_is_moderator",
    "community_is_room_member",
    "community_can_read_room",
    "community_can_post",
    "community_moderate_message_core"
  ]) {
    assert.ok(hardening.includes("create or replace function private." + name));
  }
  assert.ok(!hardening.includes("create or replace function public.community_can_post("));
  assert.ok(!hardening.includes("create or replace function public.community_can_read_room("));
  assert.ok(!hardening.includes("create or replace function public.community_is_room_member("));
  assert.ok(hardening.includes("create or replace function public.community_moderate_message("));
  assert.ok(hardening.includes("security invoker"));
});

test("SECURITY DEFINER helpers are private and pin an empty search path", () => {
  const occurrences = hardening.split("security definer").length - 1;
  assert.equal(occurrences, 5);
  assert.equal(hardening.split("set search_path = ''").length - 1, 7);
  assert.ok(hardening.includes("grant usage on schema private to authenticated"));
  assert.ok(hardening.includes("grant execute on function private.community_moderate_message_core(uuid, text, text) to authenticated"));
});

test("community member INSERT uses one permissive policy for self-join or moderator invite", () => {
  assert.ok(hardening.includes("create policy community_members_insert"));
  assert.ok(!hardening.includes("create policy community_members_join_public_room"));
  assert.ok(!hardening.includes("create policy community_members_moderator_invite"));
  assert.ok(hardening.includes("or (select private.community_is_moderator())"));
});

test("auth identity helpers are evaluated through statement subqueries in RLS expressions", () => {
  assert.ok(hardening.includes("user_id = (select auth.uid())"));
  assert.ok(hardening.includes("author_id = (select auth.uid())"));
  assert.ok(hardening.includes("reporter_id = (select auth.uid())"));
});

const realtimeMigration = await readFile(
  new URL("../supabase/migrations/20261217170000_community_realtime_replay_rls.sql", import.meta.url),
  "utf8"
);

test("Realtime access is scoped to strict community room topic IDs", () => {
  assert.match(realtimeMigration, /community:room:/);
  assert.match(realtimeMigration, /create policy community_realtime_read_broadcast/);
  assert.match(realtimeMigration, /create policy community_realtime_insert_broadcast_and_persistence/);
  assert.match(realtimeMigration, /private\.community_can_read_room/);
  assert.match(realtimeMigration, /private\.community_can_post/);
  assert.match(realtimeMigration, /topic = \(select realtime\.topic\(\)\)/);
});

test("Realtime Replay stores only broadcast/persistence for authorized active members", () => {
  assert.match(realtimeMigration, /extension = 'broadcast'/);
  assert.match(realtimeMigration, /extension in \('broadcast', 'persistence'\)/);
  assert.match(realtimeMigration, /private\.community_realtime_room_id/);
  assert.doesNotMatch(realtimeMigration, /alter table realtime\.messages/i);
  assert.doesNotMatch(realtimeMigration, /create policy .* to anon/i);
});

test("Realtime room-topic parser fails closed for unrelated topics", () => {
  assert.match(realtimeMigration, /else null::uuid/);
  assert.match(realtimeMigration, /\^community:room:/);
});
