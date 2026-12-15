# Community Core Schema — Phase 1

**Status:** proposed migration on a feature branch; not applied to any Supabase project.

## Scope

This migration provides the first authenticated, moderated discussion layer for the independent Foresight Community portal:

- Public and private rooms with open, locked and archived states.
- Room memberships with member, moderator and owner roles, plus invited, active, muted and banned states.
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
- Message moderation runs through a narrowly scoped security-definer function and records the actor, action and reason.

The JWT claim is a trust boundary: the platform's trusted server-side identity service must provision and revoke moderator claims. Do not expose a client-side role editor.

## Not enabled by this migration

Public anonymous posting, DMs, teams, leaderboards, reputation rewards, voice rooms, speech translation, translation billing, Pi payments, payouts, agent execution, external tool execution and wallet access remain out of scope. No agent receives user wallet keys or signing authority.

## Validation and rollout

The repository CI runs Node contract tests, TypeScript checks and a Next.js production build. The contract tests inspect the migration's security invariants; they are not a substitute for applying the migration to a disposable Supabase development branch and running real PostgreSQL/RLS integration tests.

Before any live rollout:

1. Confirm the portal's actual Supabase Auth identity mapping and trusted moderator-claim issuer.
2. Apply the migration to a dedicated Community development project/branch only.
3. Add integration tests for anon, authenticated, member, muted, banned and moderator JWTs, including private-room boundaries and concurrent moderation.
4. Verify retention, appeals, abuse escalation and deletion policy with the privacy/moderation owner.
5. Keep public community entry disabled until the end-to-end Pi Browser acceptance test and operational moderation coverage pass.

No production Supabase project, Mainnet setting, payment setting, Worker, Vercel deployment or user record is changed by this migration PR.
