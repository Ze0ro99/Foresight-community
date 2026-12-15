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
    assert.match(
      migration,
      new RegExp("alter table public\\." + table + " enable row level security", "i"),
      table + " must have RLS enabled"
    );
  }
});

test("anonymous access is revoked and authenticated access is explicitly granted", () => {
  assert.match(migration, /revoke all on table[\\s\\S]*?from anon, authenticated/i);
  assert.match(migration, /grant select on public\\.community_rooms to authenticated/i);
  assert.match(migration, /grant insert \\(slug, title, description, visibility, status, created_by\\)/i);
  assert.doesNotMatch(migration, /grant [^;]+ to anon/i);
});

test("message originals are append-only for client roles", () => {
  assert.match(
    migration,
    /grant insert \\(room_id, author_id, original_body, original_locale, translation_consent\\)/i
  );
  assert.match(
    migration,
    /grant insert \\(message_id, reporter_id, reason, details\\)/i
  );
  assert.doesNotMatch(migration, /grant [^;]*update[^;]*community_messages/i);
  assert.doesNotMatch(migration, /grant [^;]*delete[^;]*community_messages/i);
  assert.match(migration, /original_body text not null/i);
  assert.match(migration, /translation_consent boolean not null default false/i);
});

test("only trusted app metadata grants moderator authority", () => {
  assert.match(migration, /auth\\.jwt\\(\\)\\s*->\\s*'app_metadata'/i);
  assert.doesNotMatch(migration, /auth\\.jwt\\(\\)\\s*->\\s*'user_metadata'/i);
  assert.match(
    migration,
    /revoke all on function public\\.community_moderate_message\\(uuid, text, text\\) from public, anon/i
  );
  assert.match(
    migration,
    /grant execute on function public\\.community_moderate_message\\(uuid, text, text\\) to authenticated/i
  );
});

test("self-join is restricted to active public rooms and member role", () => {
  assert.match(migration, /create policy community_members_join_public_room/i);
  assert.match(migration, /user_id = auth\\.uid\\(\\)[\\s\\S]*?role = 'member'[\\s\\S]*?status = 'active'/i);
  assert.match(migration, /r\\.visibility = 'public'[\\s\\S]*?r\\.status = 'open'/i);
});

test("reports are private, deduplicated per message, and moderator-updated only", () => {
  assert.match(migration, /unique \\(message_id, reporter_id\\)/i);
  assert.match(
    migration,
    /using \\(reporter_id = auth\\.uid\\(\\) or public\\.community_is_moderator\\(\\)\\)/i
  );
  assert.match(migration, /grant update \\(status\\) on public\\.community_reports to authenticated/i);
});

test("moderation actions are audited and constrained to the supported action set", () => {
  assert.match(migration, /action in \\('hide', 'restore', 'remove'\\)/i);
  assert.match(migration, /insert into public\\.community_moderation_events/i);
  assert.match(migration, /actor_id, action, reason/i);
});

test("the database migration does not enable payments, payouts, wallet or voice features", () => {
  assert.doesNotMatch(migration, /service_role|wallet|stellar|payout|voice|payment/i);
});
