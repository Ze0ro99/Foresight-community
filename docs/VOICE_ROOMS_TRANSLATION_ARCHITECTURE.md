# Community Rooms, Teams and Multilingual Voice — Architecture Blueprint

**Status:** implementation blueprint; not a claim of a live service  
**Target:** Foresight Community on Pi Browser, desktop browsers and Pi Desktop/SoloHost  
**Design rule:** independent community product surface, shared platform identity and payment authority

## 1. Product boundaries

Foresight Community owns rooms, messages, audio sessions, translation variants, teams, contribution events, reputation snapshots, moderation and appeals. It does not own Pi authentication, payment verification, subscription entitlements, wallet balances or the canonical user profile.

The platform shell remains the authority for:
- Pi SDK authentication and server-side Pi UID verification.
- Session issuance, global profile identity, locale and accessibility preferences.
- Payment approval/completion, receipts, subscription entitlements and network selection.
- Shared navigation, theme, application-level privacy settings and audit correlation IDs.

The community service receives a short-lived, server-issued user context from the platform. It never trusts a browser-supplied Pi UID, username or wallet address as proof of identity, and it never receives a wallet seed, signing key, Pi server API key or Supabase service-role key.

Portal separation is a service boundary, not a visual merge. Community pages keep their own navigation, room list, meeting controls, team workspace and moderation console. Shared platform components are consumed through versioned contracts; intelligence-map panels, wallet controls and unrelated agent dashboards do not get copied into the community interface.

## 2. Information architecture

1. **Community home** — followed rooms, announcements, invitations, unread state and language preference.
2. **Public rooms** — discoverable topic rooms with visible rules, moderators, member count and safety status.
3. **Private rooms** — invite-only membership, explicit join approval and per-room roles.
4. **Direct conversations** — optional, user-controlled, blockable and never included in public rankings.
5. **Live voice rooms** — scheduled or drop-in meetings with speaker queue, room host, moderator, captions, listener-language selection and leave/mute controls.
6. **Teams** — membership, roles, goals, tasks, contribution evidence, shared files and transparent accounting previews.
7. **Profile and reputation** — public handle and opt-in achievements only; private account fields remain private.
8. **Leaderboard** — dated, explainable snapshots with category and opt-out controls.
9. **Trust and safety** — report, mute, block, moderator action history, appeals and community rules.

Each portal route is responsive and has independent empty/loading/error states. Arabic is full RTL; mixed Arabic/English content and number formats must be isolated correctly. Desktop supports multi-pane layouts; phones use a single-column room-first layout with sticky mic/caption controls and safe-area insets.

## 3. Core data model

Use separate service-owned tables (names are proposed schema identifiers, not existing deployed tables):

- `community_rooms`: room ID, owner, public/private visibility, title, language policy, rules revision, status and timestamps.
- `community_room_members`: room/user membership, role, join state, consent revision, mute/ban state and audit timestamps.
- `community_messages`: immutable canonical message, author, room, type, source locale, content hash, created time, edit/tombstone policy and moderation state.
- `community_message_translations`: message ID, target locale, translated text, provider/model/version, quality state and generated time. A translation never replaces the original.
- `community_reports`, `community_moderation_actions`, `community_appeals`: report reason, evidence reference, moderator decision, appeal state and retention rules.
- `community_teams`, `community_team_members`, `community_team_tasks`: team membership, explicit roles, task ownership and completion evidence.
- `community_contribution_events`: append-only, deduplicated domain events with source, actor, event type, evidence reference and verification state.
- `community_reputation_snapshots`, `community_leaderboard_snapshots`: versioned scoring rule, snapshot window, input watermark and reproducible ranking rows.
- `community_voice_sessions`, `community_voice_participants`: room session, host, locale, participant role, consent version, transport metadata and expiry. Do not store raw audio by default.

All tables are tenant/room scoped. Apply RLS and server-side authorization tests for owner, member, moderator and non-member roles. Private conversations must not be readable by room members or leaderboard APIs. Moderators see only the evidence needed to resolve a report, with access audited.

## 4. Original-preserving message translation

The canonical message is stored once. Translations are separate derived records keyed by message ID, target locale and translation version. The client shows a clear translation label and offers the original text at all times.

Required behavior:
- Use the recipient's chosen locale, with an explicit per-room override where appropriate.
- Keep message ID, sender, ordering, reply links and timestamps stable across language views.
- If language detection or translation fails, show the original and a labelled unavailable state; never hide or reorder the message.
- Do not translate code blocks, URLs, cryptographic strings or user-designated protected terms without an explicit safe policy.
- Apply report/block controls to both original and derived views. A translation error must not erase report context.
- Do not train a model on community content by default. Any opt-in dataset use needs separate consent, retention, deletion and revocation controls.

Translation quotas and billing are a separate optional product from Premium. A price proposal is not a live price: do not charge, create entitlement or advertise a paid translation tier until Pi payment verification, service metering, cancellation, support and refund/appeal policy pass end-to-end tests.

## 5. Multilingual live voice: media plane and language plane

### 5.1 Media transport

Use an open-source WebRTC Selective Forwarding Unit (SFU) such as self-hosted LiveKit as the first architecture candidate. Jitsi is a viable alternative if its room model and operational constraints better fit the pilot. Choose one after a Pi Browser compatibility spike; do not bundle two competing media stacks into the first release.

The SFU handles signaling, room membership, audio track routing and reconnection. It is not the speech translator. Keep the media plane independent from community persistence and from the Pi ledger.

### 5.2 Speech pipeline

For each speaker, an opted-in speech worker receives a bounded audio stream and performs:

1. Voice activity detection and streaming speech-to-text (STT) in the detected/source language.
2. Translation of text into the set of listener languages currently present in that session.
3. Text-to-speech (TTS) synthesis for each distinct target language/voice profile.
4. Publish one translated audio track per speaker + target language, then route that track only to listeners who selected that language.
5. Send timed captions and the source transcript as separate, clearly labelled data messages.

Deduplicate work by distinct target language rather than by listener. If ten listeners select Arabic, generate one Arabic track for that speaker and distribute it to those ten listeners. If two languages are selected, generate two target tracks. Preserve the speaker's original audio as a separate optional track; each listener may choose original, translated audio, captions-only or muted.

Do not clone a participant's voice by default. Use a neutral, clearly synthetic voice unless the speaker gives explicit, revocable consent to voice conversion. Never synthesize a participant's voice for another purpose or outside the live session.

### 5.3 Free-first model hosting

Keep STT, translation and TTS behind provider adapters so models can be changed without changing room APIs. Evaluate open-source models by actual language coverage, streaming latency, RAM/VRAM, CPU, license and model-card restrictions. A code package's open-source licence does not automatically grant commercial rights to every downloaded model or voice.

Execution priority:
1. Reuse a cached translation only when the source transcript, target language, model version and consent scope match.
2. Use an opted-in local/private worker with published resource limits.
3. Use an explicitly approved and budgeted hosting service only when the product owner enables it.
4. If no eligible worker is available, fall back to original audio + captions or original audio only; never make a surprise paid API call.

A Pioneer device is not silently enrolled as a worker. The owner sees which data leaves the browser, the selected model/provider, expected resource consumption, retention and cancellation controls. The worker must not receive private messages or unrelated profile data.

Initial pilot should support a small, documented set of language pairs and expand only after quality/latency testing. "All languages in real time" is a product goal, not a release claim. Show the actual detected and translated language and mark low-confidence transcription. Use a latency objective as a measured SLO, not a guarantee.

### 5.4 Voice session privacy

- Default to no audio recording and no long-term raw-audio storage.
- Show a visible mic/camera state and a clear participant consent notice before joining.
- Provide push-to-talk, mute, deafen, leave, speaker queue, host lock and moderator removal.
- Encrypt media transport using the SFU's supported WebRTC security; keep room tokens short-lived and scoped to one room.
- Do not place access tokens in URLs or client logs.
- Delete transient audio buffers promptly after processing; document transcript retention separately.
- Public sessions need host and moderator tools, report flow and an emergency room-lock control.
- Private sessions are excluded from public search and leaderboards.

## 6. Teams, reputation and leaderboards

Teams are domain workspaces, not public chat groups with automatic financial rights. Team owners assign roles and define task/contribution rules before an earning or scoring period begins.

Reputation must be based on verified, deduplicated events such as:
- A task accepted by its owner and reviewer.
- A useful answer marked helpful under a bounded anti-abuse rule.
- A published agent/contract artifact that passed review and received verified usage.
- A resolved moderation or community-support action, where the participant opted into credit.

Do not reward message volume, time connected, microphone time, heartbeat frequency, raw compute claims, self-awarded likes or repeated activity between controlled accounts. Community reputation and agent/contract ratings are different metrics and must remain separate.

Each leaderboard row includes the scoring-rule version, category, date range, snapshot time and an explanation of how points were earned. Provide opt-out, appeal and correction procedures. Never reveal wallet IDs, private room membership, private messages, email, device details or exact account identifiers in public rankings.

If team revenue sharing is ever enabled, calculate from an immutable, eligible-member snapshot and an explicit team agreement for that earning period. A preview is not a payout. The community service cannot edit wallet balances or mark a Pi settlement completed; only the central payment service can reconcile a verified transaction.

## 7. Pi integration and packaging

- Embed the official Pi SDK in the platform shell and use the shell's server-verified session context for community APIs.
- Launch the same responsive web experience inside Pi Browser and standard desktop/mobile browsers; detect unsupported WebRTC features and show a graceful fallback.
- Package optional local speech workers for Pi Desktop/SoloHost only after package-scope, resource, network and persistence tests pass. A worker package is separate from the public web portal.
- Give local workers only the exact room-scoped, short-lived job token and the minimum audio/transcript access required; no wallet, signing, general shell or Supabase service-role permissions.
- Keep Pi Network payments separate from the real-time media pipeline. No Pi transaction is required to join a free room unless a separately reviewed product tier explicitly says otherwise.
- Pi blockchain consensus and Soroban contracts are not used to stream audio or execute LLM inference. If a future contract records a team settlement commitment, it handles deterministic ledger state only, after Pi-specific Mainnet capability verification and audit.

Pi's public-chat-room feature may be used as a separate low-cost community channel if the app's Ecosystem listing and policy eligibility are confirmed. It is not a substitute for an embedded, multilingual Foresight room service.

## 8. Safety and moderation

Every public room has a published policy, designated moderators, reporting, anti-spam controls, block/mute and appeals before launch. Private-room owners retain invitation control; moderator actions are scoped and logged. A room cannot be made public merely by changing a client flag.

The moderation pipeline must be multilingual and evidence-aware. Automatic detection can queue content for review or apply a published narrow rule; consequential account sanctions require an appealable decision. Preserve the original and translation when recording a report, protect reporter identity and avoid revealing moderation evidence to the reported user.

## 9. Phased delivery and release gates

### Phase A — community foundation
- Confirm repository routes, current DB ownership, existing profile/session API and Pi network separation.
- Implement room/member/message contracts, RLS, message ordering, report/block/mute and moderator/appeal UI.
- Pass adversarial role tests, private-room isolation tests, data deletion and audit tests.

### Phase B — teams and transparent reputation
- Implement team creation, invitations, roles, tasks and verified contribution events.
- Add deterministic reputation rules, versioned weekly snapshots, opt-out and appeals.
- Verify deduplication, reproducibility, privacy and no fabricated balances.

### Phase C — text translation
- Add locale selection, original/translated view, per-locale translation cache, quota meter and deterministic fallback.
- Validate supported language pairs, quality, prompt/data boundary, retention and cost limits.
- Keep paid translation disabled until the separate Pi payment flow is verified.

### Phase D — voice-room proof of concept
- Validate WebRTC and microphone permissions inside Pi Browser on Android and iOS, plus desktop Chrome/Firefox.
- Deploy a disposable self-hosted SFU test environment, not Mainnet production.
- Test 2, 4 and 8 participants, reconnect, language fan-out, background/noise conditions, captions, mute and moderator controls.
- Measure end-to-end delay, STT error rate, translation quality, audio drop rate, CPU/RAM and per-minute operating cost.
- Test local-worker opt-in and revoke. Do not store raw audio by default.

### Phase E — public launch
- Complete Pi Ecosystem listing/policy checks and human moderation staffing.
- Conduct privacy, security, threat-model and accessibility reviews.
- Run a controlled, invitation-only pilot with published limitations and rollback.
- Enable public discovery only after all acceptance gates pass.

## 10. Definition of done

A feature is "live" only when its code is merged, its database and RLS migrations are deployed through the approved path, its service is running, integration tests pass against the selected network, and the actual Pi Browser/desktop/mobile acceptance tests pass. A README, design, draft PR, green build, external demo or empty Vercel project is not evidence that the feature is live.

## 11. External implementation references

- LiveKit open-source WebRTC SFU and deployment documentation: https://github.com/livekit/livekit and https://docs.livekit.io/transport/self-hosting/
- LiveKit distributed deployment and Redis-backed multi-node operation: https://docs.livekit.io/transport/self-hosting/deployment/
- Jitsi Meet open-source alternative: https://github.com/jitsi/jitsi-meet
- Pi Developer Platform documentation: https://developers.minepi.com/docs/
- Pi Community Chat Rooms policy and developer process: https://developers.minepi.com/docs/chat-rooms
