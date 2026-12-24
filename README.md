# Foresight Community

A separately deployed collaboration portal for Foresight Paths. The current production UI is a bilingual, interactive **preview workspace**; it does not yet provide live community messaging.

## Available in the preview

- Responsive community workspace with room navigation and local search.
- Arabic and English UI with RTL/LTR direction and matching language semantics.
- A guidelines view covering privacy, evidence quality, moderation and original-message preservation.
- Clearly marked sample rooms, sample names and illustrative messages.

All room counts, names, timestamps and message bodies shown in the workspace are demonstration content, not live users or telemetry.

## Database and security foundation

The Phase 1 schema in `supabase/migrations/20261215190000_community_core.sql` defines rooms, memberships, append-only original messages, private reports and audited moderation actions. The follow-up `20261217160000_community_rls_hardening.sql` moves privileged helpers to the non-exposed `private` schema, exposes only narrow `SECURITY INVOKER` wrappers and optimizes row-level policies. All five tables have RLS enabled.

Both core migrations have been applied to the **shared Foresight development project** (`foresight-paths-dev`) for schema validation only. This is not a dedicated Community database: it is shared with other existing development features. The migrations have **not** been applied to Mainnet or any Community Production database. The five core Community tables contain no live user, room, message or report rows.

The follow-up Realtime migration `20261217170000_community_realtime_replay_rls.sql` scopes Broadcast read access and Broadcast/Replay persistence writes to authenticated, authorized `community:room:<uuid>` topics. It does not enable anonymous access or change the project's global Realtime setting.

CI runs schema contract tests and a PostgreSQL 16 integration suite using a minimal Supabase Auth compatibility shim. Those tests validate PostgreSQL policy behavior; they do **not** prove that the Pi identity bridge or Supabase Auth integration is deployed. After the RLS hardening migration, Supabase security, performance and health advisor checks returned no warning findings in the shared development project.

## Not live yet

- Pi sign-in to Supabase Auth identity mapping.
- Persistent rooms, real messages, room joins/invites and reporting.
- Notifications, live translation workers, team collaboration, voice rooms, reputation, badges and rewards.
- Translation billing, Pi payments, wallet signing, payouts, PFO/PFOs settlement or paid agent hosting.

The original-preserving translation migration is committed on the feature branch as `20261224105820_community_message_translations.sql` and was applied to the shared Development project on 2026-12-24. Its recorded migration version now matches the repository filename. A transaction-scoped PostgreSQL smoke test verified consent, room membership, moderator review visibility, canonical-original preservation and client write denial; the test rolled back and left the translation, room, message and report tables at zero rows. No translation provider, automatic translation job, live translation row, Mainnet migration or Community Production migration is active.

The preview's message composer and report actions remain disabled. The Realtime database policies are validated groundwork only; no live client or Pi-to-Supabase identity bridge is connected yet. Do not treat the sample UI as a live chat service.

## Network and payment boundaries

Mainnet and Testnet Pi API origins must remain separate. Never copy user, wallet, payment or entitlement records between networks. The Community portal does not create a second Pi identity or its own wallet/payment ledger.

## Development

```bash
npm install
npm test
npm run lint
npm run build
```

Before live launch, require a server-verified Pi access token, a trusted Pi-to-Supabase identity bridge, real Supabase JWT/RLS tests, a dedicated production data boundary, privacy/retention/appeal rules, trained moderators and Pi Browser acceptance tests.
