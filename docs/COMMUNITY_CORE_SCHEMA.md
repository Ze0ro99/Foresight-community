# Community Core Schema — Phase 1

**Status:** migration and RLS hardening are committed on `main` and applied to the shared Foresight development project only. They are not applied to Mainnet or Community Production.

## Scope

This migration provides the first authenticated, moderated discussion layer for the independent Foresight Community portal:

- Public and private rooms with open, locked and archived states.
- Room memberships with member, moderator and owner roles, plus invited, active, muted and banned states. Trusted moderators can apply or revoke mute/ban status; banned members lose access to the room even when it is public.
- Append-only original messages. The original body and language remain the canonical record.
- Explicit, per-message translation consent. Translation records and translation workers are intentionally not part of this phase.
- User reports with private reporter details and moderator-only queue access.
- Moderator actions to hide, restore or remove a message, each written to an append-only audit table.

The portal does not create a second Pi identity or duplicate the platform's canonical profile. Rows reference Supabase Auth user IDs; the Pi-auth-to-Supabase identity mapping must be confirmed by the platform integration before a production rollout.

## Security model

- Row Level Security is enabled on every table in this migration.
- All table privileges are revoked from anon and authenticated before narrow authenticated grants are applied.
- Room creation and room metadata changes are moderator-only.
- A user can join only a public, open room, and can create messages only while an active member of an open room (or a trusted moderator).
- Regular client roles cannot update or delete original messages.
- A report is readable only by its reporter and trusted moderators; a user can report the same message once.
- Moderator authority comes only from the trusted app_metadata.community_role JWT claim. A user-editable profile field or user_metadata value must never grant moderation authority.
- Message moderation runs through a narrowly scoped security-definer function and records the actor, action and reason. NULL and unrecognized actions are rejected before any message mutation.

The JWT claim is a trust boundary: the platform's trusted server-side identity service must provision and revoke moderator claims. Do not expose a client-side role editor. The `SECURITY DEFINER` predicate functions live in the non-exposed `private` schema; only narrowly scoped `SECURITY INVOKER` wrappers are exposed.

## Not enabled by this migration

Public anonymous posting, DMs, teams, leaderboards, reputation rewards, voice rooms, speech translation, translation billing, Pi payments, payouts, agent execution, external tool execution and wallet access remain out of scope. No agent receives user wallet keys or signing authority.

## Validation and rollout

The repository CI runs Node contract tests, a disposable PostgreSQL 16 instance with real RLS behavior tests, TypeScript checks and a Next.js production build. The SQL integration test creates only a minimal `auth.uid()` / `auth.jwt()` compatibility shim to verify PostgreSQL grants and policies. It is not a full Supabase Auth or Pi identity integration test.

Before any live rollout:

1. Complete the server-verified Pi identity-to-Supabase Auth mapping and trusted moderator-claim issuer.
2. Apply the migration to a dedicated Community development project/branch only.
3. Repeat the tests with real Supabase Auth JWTs and confirm the trusted server-side Pi identity bridge provisions only approved `app_metadata` moderator claims.
4. Add concurrency tests for simultaneous reports/moderation, and verify retention, appeals, abuse escalation and deletion policy with the privacy/moderation owner.
5. Keep public community entry disabled until Pi Browser acceptance tests and operational moderation coverage pass.

The migration rollout in December 2026 touched only the existing shared Development project. No Mainnet/Production Supabase project, Pi payment setting, wallet, Worker, or user record was changed. The Community schema tables remain empty.


## Realtime Broadcast and Replay boundary

The follow-up migration `20261217170000_community_realtime_replay_rls.sql` adds two narrowly scoped policies to Supabase's existing `realtime.messages` table in the shared Development project:

- Read/join is authorized only for a `community:room:<uuid>` topic whose room passes `private.community_can_read_room`.
- Broadcast and persistence writes are authorized only for a room where `private.community_can_post` is true. Muted and banned users therefore cannot send or store messages.
- The topic parser accepts a strict UUID form and returns NULL for unrelated topics, leaving other Realtime topics untouched.
- The migration does not alter or recreate `realtime.messages`, enable anonymous access or change the project's global Realtime public-channel setting.

The intended client uses private channels only. After the Pi-to-Supabase identity bridge exists, message broadcasts can opt in to Replay with an application-selected TTL (initially 24 hours) and `ack: true`. Typing indicators and presence are not persisted. This database policy layer is not itself a live chat implementation; no Community client currently sends Realtime messages.

The disposable PostgreSQL integration test provides a minimal `realtime.messages` and `realtime.topic()` fixture to verify policy decisions for active members, muted members, banned members and private-room non-members.
