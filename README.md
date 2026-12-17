# Foresight Community

A separately deployed collaboration portal for Foresight Paths. The current production UI is a bilingual, interactive **preview workspace**; it does not yet provide live community messaging.

## Available in the preview

- Responsive community workspace with room navigation and local search.
- Arabic and English UI with RTL/LTR direction and matching language semantics.
- A guidelines view covering privacy, evidence quality, moderation and original-message preservation.
- Clearly marked sample rooms, sample names and illustrative messages.

All room counts, names, timestamps and message bodies shown in the workspace are demonstration content, not live users or telemetry.

## Database and security foundation

The Phase 1 schema in `supabase/migrations/20261215190000_community_core.sql` defines rooms, memberships, append-only original messages, private reports and audited moderation actions. Row-level security is enabled and privileges are explicitly scoped to authenticated users.

CI runs schema contract tests and a PostgreSQL 16 integration suite using a minimal Supabase Auth compatibility shim. Those tests validate PostgreSQL policy behavior; they do **not** prove that the Pi identity bridge or Supabase Auth integration is deployed.

The migration has not been applied to a Supabase project. It remains staged until a dedicated Community development database is available without adding ongoing cost.

## Not live yet

- Pi sign-in to Supabase Auth identity mapping.
- Persistent rooms, real messages, room joins/invites and reporting.
- Notifications, original-preserving translation, team collaboration, voice rooms, reputation, badges and rewards.
- Translation billing, Pi payments, wallet signing, payouts, PFO/PFOs settlement or paid agent hosting.

The preview's message composer and report actions remain disabled. The Realtime policies are staged and validated in the shared Dev project; no live client or Pi-to-Supabase identity bridge is connected yet. Do not treat the sample UI as a live chat service.

## Network and payment boundaries

Mainnet and Testnet Pi API origins must remain separate. Never copy user, wallet, payment or entitlement records between networks. The Community portal does not create a second Pi identity or its own wallet/payment ledger.

## Development

```bash
npm install
npm test
npm run lint
npm run build
```

Before live launch, require a server-verified Pi access token, a trusted Pi-to-Supabase identity bridge, real Supabase JWT/RLS tests, privacy/retention/appeal rules, trained moderators and Pi Browser acceptance tests.
