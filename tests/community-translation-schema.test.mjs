import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";

const migration = readFileSync(
  new URL("../supabase/migrations/20261224120000_community_message_translations.sql", import.meta.url),
  "utf8"
);
const originalMessages = readFileSync(
  new URL("../supabase/migrations/20261215190000_community_core.sql", import.meta.url),
  "utf8"
);

test("translation storage is separate from the canonical original message", () => {
  assert.match(migration, /create table public\.community_message_translations/);
  assert.match(migration, /message_id uuid not null[\s\S]*references public\.community_messages\(id\)/);
  assert.match(migration, /source_body_sha256 text not null/);
  assert.match(migration, /target_locale text not null/);
  assert.match(migration, /translated_body text/);
  assert.match(originalMessages, /original_body text not null/);
  assert.match(originalMessages, /translation_consent boolean not null default false/);
  assert.doesNotMatch(migration, /update public\.community_messages|set original_body/i);
});

test("only a user-consented, visible source message in a readable room exposes its translation", () => {
  assert.match(migration, /m\.translation_consent = true/);
  assert.match(migration, /m\.moderation_status = 'visible'/);
  assert.match(migration, /private\.community_can_read_room\(m\.room_id\)/);
  assert.match(migration, /create policy community_message_translations_read/);
});

test("authenticated clients can read but cannot create, replace or delete translated content", () => {
  assert.match(migration, /revoke all on table public\.community_message_translations from public, anon, authenticated/);
  assert.match(migration, /grant select on public\.community_message_translations to authenticated/);
  assert.doesNotMatch(migration, /grant (insert|update|delete|all)[\s\S]{0,120}community_message_translations/i);
});

test("translation provenance, target locale and cache invalidation are constrained", () => {
  assert.match(migration, /source_body_sha256 ~ '\^\[0-9a-f\]\{64\}\$'/);
  assert.match(migration, /provider_key in \('workers_ai', 'gemini', 'local', 'human_review'\)/);
  assert.match(migration, /prompt_version/);
  assert.match(migration, /unique \(message_id, target_locale, source_body_sha256, prompt_version\)/);
  assert.match(migration, /translation_status in \('ready', 'needs_review', 'stale', 'failed'\)/);
  assert.match(migration, /translation_status in \('ready', 'needs_review'\) and translated_body is not null/);
  assert.match(migration, /translation_status in \('stale', 'failed'\) and translated_body is null/);
  assert.match(migration, /translation_status = 'ready'[\s\S]*translation_status = 'needs_review'[\s\S]*private\.community_is_moderator\(\)/);
});

test("storage migration does not activate a model provider or live messaging endpoint", () => {
  assert.doesNotMatch(migration, /create (or replace )?function .*translate|create policy .*insert|grant execute/i);
  assert.match(migration, /does not configure or activate any translation provider/);
});
