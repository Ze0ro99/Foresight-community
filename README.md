# Foresight Community

A standalone collaboration workspace foundation for Foresight Paths.

## Current implementation

- Responsive community workspace shell with room navigation, search and a guidelines view.
- Arabic/English client-side preview with right-to-left / left-to-right layout.
- Sample rooms and sample messages are illustrative only and are clearly labelled as demo content.
- Room navigation, local search and locale switching are client-side preview interactions.

## Not live yet

The current UI does **not** connect to live community data. Message sending, reporting, room creation, private-room membership, notifications, translation, voice, teams, rewards and contribution reputation remain disabled or unimplemented. The demo does not submit or persist messages.

The proposed database schema and PostgreSQL 16 RLS tests live in the open community PR chain. They are not deployed to a Supabase project. Before enabling any live feature, the project requires a trusted Pi identity-to-Supabase Auth bridge, real JWT/RLS integration coverage, privacy/retention/moderation policies, operational moderators and Pi Browser acceptance tests.

## Security and rollout boundaries

- No Mainnet or Testnet payment, signing, wallet custody or PFO/PFOs settlement.
- No production Supabase migration or user-data changes.
- Treat all UI sample names, counts, messages and times as demonstration content, not real members or telemetry.
- Keep original messages immutable if translations are added later; translations must be separately labelled and consent-based.

## Validation

```bash
npm test
npm run lint
npm run build
```
