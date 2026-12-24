# Original-preserving message translation contract

## Status

This PR adds the database contract and tests. On 2026-12-24, the additive migration was applied to the shared `foresight-paths-dev` project as migration version `20261224105820`, using the matching repository filename `20261224105820_community_message_translations.sql`. A transaction-scoped live PostgreSQL smoke test verified consent gating, private-room access, moderator-only `needs_review` visibility, original-message preservation and denial of client writes. The transaction was rolled back; the translation, rooms, messages and reports tables all remain empty. This does not enable Community chat, deploy a translation worker, call a model, write any lasting translation row, or enable billing. No migration was applied to Mainnet or Community Production.

## Canonical message

- `community_messages.original_body` and `original_locale` remain the canonical source.
- Client roles still have no UPDATE or DELETE grant on the original message table.
- Translation output is stored in the separate `community_message_translations` table.
- Each translation is bound to the source message ID, source-body SHA-256, source locale, target locale, provider label, model ID and prompt version.
- A changed original body yields a different source hash and therefore cannot silently reuse an old translation record.
- Translation status distinguishes `ready`, `needs_review`, `stale` and `failed`. `ready` and `needs_review` rows retain translated text; only a trusted moderator may read `needs_review`. `stale` and `failed` rows carry no displayed translation text.

## Consent and read authorization

A translation is visible only when all of these are true:
1. The source message explicitly has `translation_consent = true`.
2. The source message is still `moderation_status = 'visible'`.
3. The requesting authenticated user can read the source room under the existing private Community room-access helper.
4. Ordinary members see only `ready` translations; a `needs_review` translation is visible only to a trusted moderator.

The Dev table has RLS enabled with one SELECT policy. Live grant checks confirm that `anon` has no SELECT or INSERT, `authenticated` has SELECT only and cannot insert/update/delete, and `service_role` has the server-side data privileges. The table has no policies granting anonymous access. A future server-side translation adapter must own all cache writes and must not expose provider credentials to a browser.

## Automatic translation rollout contract

A future adapter must:
- Read the canonical original and the explicit consent flag from the authorized server context.
- Validate target locale and enforce per-message length/rate/cost limits before provider calls.
- Keep provider output separate from original message content and preserve message order.
- Bind output to the source-body hash, provider/model ID and prompt version.
- Mark uncertain or policy-sensitive output `needs_review`; never represent a failed or stale translation as current.
- Retry without mutating the original; if no permitted model is available, show the original with a clear translation-unavailable state.
- Keep private room membership, moderation visibility and retention rules in force for translation reads.

No provider is configured by this PR. The Development smoke test used transaction-scoped synthetic JWT claim settings to exercise PostgreSQL policies; it is not proof of a real Pi token-to-Supabase Auth bridge. The current preview remains illustrative and sending remains disabled pending server-verified Pi identity, real Pi Browser/JWT acceptance, moderation coverage and a dedicated production data boundary.
