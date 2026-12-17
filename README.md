# Foresight Community

A community portal foundation for moderated discussions, original-preserving translation and opt-in collaboration teams. Public chat, paid translation, team revenue sharing and rewards remain disabled until privacy, moderation, identity and Pi policy gates pass.

## Scope
- Moderated community spaces and collaboration threads
- Original-preserving translated message variants
- Independent translation add-on quote, separate from Premium
- Team membership and proposed equal-share accounting preview
- Contribution reputation and badge criteria based on verified events only

## Network isolation
Separate `PI_MAINNET_API_BASE_URL` and `PI_TESTNET_API_BASE_URL` values are required for the selected Pi network. The app does not fall back to the other network. Never copy user or payment records between networks.

## Development
```bash
npm install
npm test
npm run lint
npm run build
```

A Phase 1 moderated discussion schema is proposed in `supabase/migrations/20261215190000_community_core.sql`. It is not applied to any Supabase project and does not activate public chat. CI checks its schema invariants and runs a PostgreSQL 16 RLS integration suite with a minimal Supabase Auth compatibility shim; real Pi identity and Supabase Auth integration remain release gates. See `docs/COMMUNITY_CORE_SCHEMA.md`.

The isolated repository is a foundation, not a claim that all listed services are active. Any live user content, translation billing, team revenue share, rewards or agent hosting needs a reviewed data model, RLS, consent, security and operational acceptance tests.
