# Vox Handoff

## Network cache privacy fix — 0.8.1 / 125 (2026-12-12)

- Vox now runs without a URL cache. Earlier versions let macOS save recent
  provider requests and replies unencrypted in
  `~/Library/Caches/com.andykumeda.vox`. These could include API keys, dictated
  text and meeting audio. Smart Cleanup, summaries and meeting transcription
  were affected. Dictation transcription already used an uncached session.
- `URLCache.disableShared()` is the first call in `main()`. It deletes what
  earlier versions saved and covers every session in the app, so new provider
  clients need nothing extra. The iPhone app makes the same call.
- A Mac is cleaned when 0.8.1 first starts on it. The MacBook keeps its old
  cache until then.
- Verified: 664 Swift tests, seven dictation fixtures and an unsigned build of
  both iPhone targets. In a separate program with fake secrets, the same calls
  removed every key, request and reply from the raw cache files, and later
  requests saved nothing. Starting 0.8.1 on AKsMini left only an empty cache
  database. The signed build keeps the previous designated requirement. Startup
  reported microphone permission, hotkey startup and Accessibility trust.
- Not verified: the iPhone app on a device, and a Sparkle upgrade. The MacBook
  was last verified on build 121.
- DMG length 3,036,716 bytes, SHA-256
  `8dea67b6760bfcd4f7bab1c9f6d34963a14aeeec614be3fbf56047563a31082c`.
  See the [release](https://github.com/andykumeda/vox/releases/tag/v0.8.1).

## AI chat replaces command mode — 0.8.0 / 124 (2026-12-12)

- Settings → Mode and the mode-toggle hotkey offer **AI chat** in place of
  Always command. Dictation opens in a floating chat window as an editable
  draft. Return sends the conversation to the provider and model configured for
  AI chat. The code is in `Sources/vox/Chat/`. Auto still formats dictation in
  terminals as commands. The user asked to keep this.
- A saved Always command setting becomes Auto, or Always prose where the older
  force-prose setting is on. It never turns chat on, because chat sends text to
  a model.
- Chat sends `max_completion_tokens` and no temperature. Newer OpenAI models
  reject `max_tokens` and custom temperatures.
- The chat window opts out of macOS state restoration, which can otherwise save
  a picture of the conversation to disk.
- Verified: 664 Swift tests in debug and release builds, seven dictation
  fixtures and an unsigned build of both iPhone targets. A local streaming
  server covered partial replies, Stop and a refused connection. OpenRouter's
  HTTP 401 for an invalid key was reported correctly. The signed build runs on
  AKsMini with the previous designated requirement, microphone permission,
  hotkey startup and Accessibility trust.
- A physical Fn dictation on AKsMini later reached the chat window, and
  OpenRouter returned a complete reply in 1.7 seconds according to `vox.log`.
- DMG length 3,035,669 bytes, SHA-256
  `3acbfb483d958c1f4c83bd248668d254a89bae2120b2e04285123d7a65b0a68f`.
  See the [release](https://github.com/andykumeda/vox/releases/tag/v0.8.0).

## Documentation link contrast — 0.7.99 / 123 (2026-12-12)

- The [Vox documentation page](https://andykumeda.github.io/vox/) uses a
  darker blue for all five links. WebKit measured 5.57:1 on white in light
  and dark Mac appearance. The previous 3.65:1 failed the 4.5:1 threshold.
  Underlines and destinations are unchanged. No rule was suppressed.
- The signed build is installed on AKsMini. The application source is
  unchanged from 0.7.98. See the [maintenance ledger](docs/maintenance-0.7.98.md)
  for verification and remaining manual checks.

## Maintenance and usability — 0.7.98 / 122 (2026-12-12)

- AKsMini runs the signed Mac build. The installed executable matches the
  mounted release and the Sparkle signature verified with the bundled key.
  The new process reported mic permission, hotkey startup and Accessibility
  trust. The MacBook was last verified on build 121.
- Home opens the selected meeting. Stop freezes elapsed time and selects that
  session. The panel reads one in-memory snapshot per refresh. Settings flags
  shortcut conflicts and confirms destructive actions. Empty transcripts
  cannot replace the clipboard. Existing shortcuts and retention rules remain.
- All 636 Swift tests and seven dictation fixtures passed locally. Both iPhone
  targets built unsigned. Keyboard onboarding replaces the host-only test
  recording. Physical iPhone handoff, live Mac capture, paste, remote input,
  permission prompts and an actual Sparkle upgrade remain manual.
- See the [maintenance ledger](docs/maintenance-0.7.98.md) for cleanup scope,
  rendered UI checks, recommended follow-ups, release hashes and public links.

## Dictation reliability — 0.7.97 / 121 (2026-12-12)

- The signed Mac release is installed on AKsMini and the MacBook. Both
  executables match the mounted DMG. Both reported microphone permission,
  hotkey initialization and Accessibility trust. The MacBook used the public
  DMG directly. Sparkle installation and physical Fn dictation remain
  unverified. See [release verification](docs/mobile-pr10-review.md).
- GitHub-hosted dictation and release checks use the default Xcode toolchain
  on macos-latest. PR checks run history, cancellation, pipeline and dictation
  regressions. Release Gate is still manual/tag only. Neither publishes.
- Mac history retries key access and applies retention without waiting for
  another dictation. On iPhone, unreadable history blocks writes; keyboard and
  Intent use one recorder and cancellation path. Mobile cleanup no longer
  includes a dictionary prompt. See [iPhone checks](Mobile/README.md).
- [PR 10 review verification](docs/mobile-pr10-review.md) covers foreground
  handoff, pre-send cancellation, interrupted requests and Intent replies.
  All 630 Swift tests and the unsigned iOS 27 app and keyboard build passed.
  Physical iPhone permission/cancel/restart, Notes insertion, macOS retention
  and paste smoke remain pending. The iPhone target is separate from the DMG.

## Brief-cue phone-call recovery — 0.7.96 / 120 (2026-12-07)

- A 20-minute phone call on Mini (meeting `665CAC09`) kept failing as "The
  transcript may be incomplete" although microphone and phone sources had text.
  Its system stream was digital silence except for about 0.3 s of call-ended
  tone (1.6 s audible span with trim padding). Deepgram correctly returned no
  words, and the empty source failed the meeting on every hourly retry. The
  background classifier could not help: the clip is shorter than one window.
- A source whose whole audible span is at most 2 s and returns no words is now
  treated as a cue, not lost speech, in both the Deepgram and chunked paths
  (`MeetingTranscriptionSession.isBriefNonSpeechCue`). Meetings with no words
  from any source still fail; longer empty sources still warn.
- The recovery scheduler now wakes when a skipped meeting becomes due instead
  of a full interval after launch. A relaunch inside the one-hour window
  previously postponed the retry until an hour after launch.
- Verified on Mini: after clearing that meeting's saved retry time (with user
  approval), 0.7.96 recovered it to Done with no warnings, 405 segments and
  a new summary. The log shows `Meeting source remote had only a brief cue`.
  Opted-out audio was then removed under the normal retention policy.
- 598 macOS + 23 VoxCore tests pass, including new brief-cue, longer-empty
  and scheduler-wake regressions; the brief-cue test fails without the fix.
- Released from Mini: fix `89acf80`, release `111d769`, tag/release
  `v0.7.96`. Designated requirement unchanged from 0.7.95. Public DMG SHA-256
  `ad1c33ff278879600b3f273bde0e8def4da350e58eb9a3ed7e3395273e05932c`,
  length 2880781; anonymous download matches. Live appcast lists 0.7.96 / 120
  with matching signature and length. Mini runs 0.7.96. MacBook installed
  0.7.96 over Tailscale SSH from the public DMG (SHA-256 matched), not via
  Sparkle; designated requirement unchanged; restart confirmed microphone
  permission, hotkey, Accessibility and built-in fallback. Sparkle delivery
  of this release and a physical Fn dictation smoke on either Mac remain
  unverified.

## Listening-only recovery and automatic meeting controls — 0.7.95 / 119

Vox accepts an isolated weak sound-classifier result when a microphone request
returns no words and another source has a transcript. The original audio stays
protected. Meeting detection can also present the controls during recording and
respects explicit dismissal. See [verification and release status](docs/meeting-listening-and-panel.md).

## Microphone attribution — 0.7.94 / 118

- The transcript window, clipboard and exports use Microphone for local-channel text. Microphone pickup alone cannot identify the person speaking. Existing records use the corrected label without rewriting their text or timestamps.
- The formatter regression and full suite pass (616 tests), along with seven dictation fixtures. Prior incomplete sessions without retained media can supply only their saved text. A partial export was verified locally on the affected MacBook. Private meeting details are excluded from this release record.

## Listening-only meetings — 0.7.93 / 117

- Verified that two empty microphone responses from a listening-only MacBook meeting contained locally classified background audio. Remote audio in the same meeting served as a speech control. No meeting content was added to the repository.
- After a successful empty microphone response, Vox checks for background audio with Apple's on-device sound classifier. Missing results, classification errors, possible speech, remote gaps, and wholly empty meetings keep their existing failure handling. A completed meeting using this check protects its audio until explicit deletion.
- Verified 616 Swift tests, seven dictation fixtures, and the classifier on the affected MacBook. Signed build installed on both Macs. This check does not remove words a provider returned or prove speaker attribution.

## Silent-source recovery — 0.7.92 / 116 (2026-11-13)

- Mini recovery smoke passed on 0.7.92: a 47-second synthetic meeting was
  stopped normally, intentionally failed with OpenRouter HTTP 400, then
  automatically recovered after the test model was restored. Both displayed
  sources contained the entire test script, the meeting showed Done, and
  temporary audio was removed. Deepgram and the default retry interval were
  restored. A prior agent-interrupted test lacks alignment; its three encrypted
  sources remain for review. A real multi-person meeting remains unverified.
- A separately captured source containing exact digital silence no longer blocks
  completion. Nonzero or unreadable audio remains eligible for transcription;
  recovery failures show the candidate's cause while preserving earlier text and audio.
- 615 Swift tests and seven dictation fixtures pass. Signed 0.7.92 is installed
  on Mini and MacBook; public feed, download SHA-256 and Sparkle signature match.
  Pages run 43479720878 passed; hosted release and regression jobs were cancelled.
- The MacBook automatically retried the preserved synthetic meeting; its Other
  transcript contains the full test script through the last sentence. A second,
  partially truncated You copy reflects microphone pickup of speaker audio.
  The meeting is marked Done and temporary audio was removed. The normal model
  and recovery interval were restored. See `docs/meeting-automatic-recovery.md`.

## Automatic recovery follow-up — 0.7.91 / 115 (2026-11-13)

- Recovery notices no longer overwrite an existing meeting failure explanation;
  they appear as warnings and can clear after successful recovery. The initial
  0.7.90 install may already have replaced some older failure explanations.
- 613 Swift tests pass; the dictation regression passed seven fixtures. Signed
  0.7.91 is installed on Mini and MacBook; public feed and download match.
  MacBook microphone and hotkey startup pass. Hosted checks were canceled and a
  real provider recovery remains unverified. See
  `docs/meeting-automatic-recovery.md`.

## Automatic meeting retranscription — 0.7.90 / 114 (2026-11-13)

- Eligible failed/incomplete meetings are retried automatically with the current
  meeting provider, on launch/wake and at the configured interval (default one
  hour). Retries may incur charges. Original audio and previous text remain intact
  until a complete candidate is saved. Cancellation stops retries for that item.
- New meetings save source availability and alignment; legacy records without both,
  capture-loss warnings, missing sources and corrupt archives remain for review.
  The MacBook had no retained audio for its earlier failed meetings.
- 612 Swift tests and seven dictation fixtures pass. Signed candidate built;
  MacBook install, public feed and live provider/meeting proof remain pending. See
  `docs/meeting-automatic-recovery.md`. Playback and audio export remain deferred.

## Transcript-first meeting audio — 0.7.89 / 113 (2026-11-13)

- Protect incomplete, failed, cancelled and interrupted meeting audio, including
  derived chunks, independently of normal retention expiry. Complete saved
  transcripts remain subject to normal retention; explicit meeting deletion
  removes audio. Empty or warning-bearing results are marked incomplete.
- 588 Swift tests and seven dictation fixtures pass. Signed release installed on
  Mini and MacBook; public feed and download match. MacBook microphone and hotkey
  startup pass; a real meeting remains unverified. Hosted CI jobs were canceled.
  Previously purged audio cannot be recovered. Saved audio is not automatically
  retranscribed. See `docs/meeting-transcript-first-protection.md`.

## Meeting reliability — 0.7.88 / 112 (2026-11-13)

- OpenAI/OpenRouter 429s and Deepgram transient failures use bounded retries;
  OpenRouter Retry-After, cancellation and partial Deepgram results are handled.
- Final-save failure alerts the user, keeps the unsaved result in memory, and
  retries saving before another meeting. Available audio may be removed after
  restart under opt-out retention. A proposed exception awaits the user's choice.
- 583 Swift tests and seven dictation fixtures pass. Signed release installed on
  Mini and MacBook; public feed and download match. MacBook microphone permission
  and hotkey startup pass; a real meeting is unverified. Hosted Release Gate and
  regression were canceled. See
  `docs/meeting-reliability-2026-11.md`.

## OpenRouter meeting rate-limit retry — 0.7.87 / 111 (2026-11-13)

- Meeting chunks retry OpenRouter HTTP 429 using the configured meeting retry
  budget; other HTTP errors remain immediate. 572 Swift tests and seven dictation
  fixtures pass. The signed release is installed on Mini and MacBook. The public
  Pages feed and downloadable DMG match the release. A real MacBook meeting remains unverified.
  See `docs/openrouter-429-retry.md`.

## Native Meeting panel and Mini hang fix — 0.7.86 / 110 (2026-11-09)

- Native Meeting title bar and macOS window buttons. All three buttons rendered
  on the Mini. Dragging moved the panel and saved its new position. Minimize
  removed it from view. Restore, display/Spaces behavior and closing during live
  capture remain manual checks. The close handler only hides the panel.
- Restart recovered the stuck Mini. The sample showed transcript-store lock
  contention caused by synchronous notification delivery while cleanup held the
  lock. Cleanup now notifies after unlocking. The regression tests observer reads.
- All 571 local Swift tests and seven dictation fixtures pass. Hosted Release Gate
  and Dictation Regression jobs were canceled because GitHub rejected the macOS
  runner. Pages passed. The Mini runs the signed public 0.7.86 build, and the public
  Sparkle feed, DMG and installed executable match. A 46-second synthetic meeting
  reached Done, saved its encrypted transcript and removed temporary audio. Vox
  stayed responsive without a restart. Second-Mac installation remains unverified. See
  `docs/deferred-meeting-controls-and-retention.md`.

## Startup resource fix — 0.7.85 / 109 (2026-11-06)

- Fixed the packaged SwiftPM service resource lookup that crashed 0.7.84 on the
  MacBook. The Mini's build-tree resource had masked the defect.
- 570 Swift tests and seven dictation fixtures pass. Signed 0.7.85 is installed
  on both Macs; MacBook startup, microphone permission and hotkey initialization
  pass with the temporary build-tree workaround removed. Spoken dictation and
  paste remain manual checks. Source `6407bfe`, GitHub release and public Sparkle
  feed agree; Pages run `42329427351` passed. The public DMG hash and Sparkle
  signature verify. See `docs/startup-resource-fix.md`.

## Meeting controls and retention — 0.7.84 / 108 (2026-11-04)

- Implementation authorized November 4: hide/restore meeting controls with remembered
  dragged position; opt-in encrypted meeting recordings for 7/30/90 days, default 30.
  Existing installs stay opted out. Policy changes apply to existing audio; active
  captures/processing are protected. Audio export, playback and retranscription remain
  deferred. See `docs/deferred-meeting-controls-and-retention.md` for exact policy.
- All four terminal cleanup paths and startup now share the retention policy.
  Original system/mic/Phone streams are encrypted in verified authenticated blocks;
  chunks/conversions are discarded. Metadata/encryption/deletion failures preserve
  audio for retry and are disclosed in meeting warnings/Settings.
- `swift test --build-system native`: 569 tests pass; seven dictation fixtures pass
  (quality 1.0, failure rate 0.0). Default Swift 6.4 SDK-cache provisioning stalled;
  repository scripts use a temporary native-build wrapper for this release.
- Deployed 0.7.84 / 108 on Mini; final signed bundle installed and LaunchAgent
  restarted (PID 67758). Strict signatures, unchanged designated requirement,
  mounted DMG identity, installed/package executable equality and Ed25519 against
  bundled public key pass. Startup reports mic permission, hotkey and Accessibility.
- Source commits `917009f` / `7173b5f`, appcast `aa629a9` and GitHub release/tag
  `v0.7.84` are pushed/published. Raw and public Sparkle feeds match version/build,
  URL, signature and 2,810,622-byte length. Anonymous public DMG matches SHA-256
  `53ea60801699210ba630a4ed643f2cea1ebee81a2960d1144c9182b512b515cc`.
  Pages deployment `41910883193`, release gate `41910887578` and source
  dictation regression `41910883916` passed.
- Native UI inspection timed out. Live drag/hide/restore, screen/Spaces changes,
  real retained multi-source capture, permission preservation and second-Mac
  Sparkle installation remain manual checks; deployed does not mean live-smoked.
- Previous 0.7.83 / 107 was documentation-only and published/installed on the Mini.
  MacBook was last recorded on 0.7.82; no new MacBook install is claimed here.

## OpenRouter meeting fix — 0.7.82 / 106 (2026-11-04)

- OpenRouter MAI-Transcribe-2 rejected synthetic M4A with HTTP 400 but accepted
  equivalent WAV. Meeting audio now converts to mono WAV before upload. Full
  Swift suite (526 app + 21 core) and seven dictation fixtures pass. See
  `docs/openrouter-meeting-fix.md` for release state and outstanding live smoke.
- Mini and MacBook run 0.7.82 / 106 from the signed public DMG; both reported
  microphone permission and hotkey startup. GitHub release is published, but
  Pages run 41877845128 is queued and the public feed still advertises 0.7.81.
  Confirm the public feed and CI; a real MacBook meeting remains unverified.
- The MacBook's failed November 4 meeting audio was purged under existing policy;
  only its encrypted record remained in the session folder. Mini meetings were
  configured for Deepgram; user reported a successful meeting two days earlier.

## Released — aligned production delivery, 0.7.81 build 105 (2026-10-30)

- Installed AKsMini app, local/GitHub Info.plist, GitHub release v0.7.81 and
  public Sparkle feed now match 0.7.81/105. This publishes the early-Fn-release
  fix previously deployed locally in 0.7.79/103 and documented in 0.7.80/104.
- AGENTS, README and UPDATING now require coordinated source/DMG/Sparkle
  delivery for every production update; local-only production builds require
  an explicit user exception. No capture/provider/routing code changed here.
- 526 macOS + 21 VoxCore tests and seven dictation fixtures pass (quality 1.0,
  failure rate 0.0). Existing Sendable warnings remain. Strict signatures,
  unchanged designated requirement, DMG checksums, EdDSA against bundled public
  key, mounted DMG version/build and installed executable equality pass.
- Mini LaunchAgent restarted as PID 1189; hotkey startup and mic permission
  pass. Source 99f2ad5 and appcast e346731 pushed. Anonymous public DMG matches
  SHA-256 `e30eea55ae57e5984e5b5f06d82d4468d1a27674a190fa486c6c39e7248e4ceb`
  and 2,774,940-byte length. Raw/live feeds match signed enclosure metadata;
  Pages deployment 41097272279 passed.
- Second-Mac Sparkle installation, live Fn/paste, USB reconnect cycling, and
  permission preservation remain manual checks. No new MacBook install is
  claimed. Unrelated existing handoff/audit/fallback edits are preserved.
- GitHub source regression 41097193603, Release Gate 41097235396, and
  appcast regression 41097273830 passed.
- Ledger: `docs/release-alignment.md`.

## MacBook capture recovered — unreleased 0.7.80 build 104 (2026-10-27)

- User prioritizes failed dictation after USB-to-built-in input switching. Keep
  this ahead of deferred features until real MacBook route/capture smoke passes.
- Logs establish an early-release bug: built-in selection succeeded, but Fn was
  released about 0.1 seconds after capture started, before the first buffer.
  Completion now respects startup health: early empty release cancels; actual
  timeout, conversion, and saving failures remain visible. README/Help updated.
- Regression failed on the original screenshot message; final `swift test` passes
  526 macOS + 21 VoxCore tests. Seven dictation fixtures pass at quality 1.0,
  failure rate 0.0. Diff whitespace, strict signatures, and equal installed/built
  executable hashes pass. Local 0.7.79/103 installed/restarted on both Macs;
  public Sparkle remains 0.7.78/102. No push/publication performed.
- User confirmed external-keyboard use explained the missing Fn events. Built-in
  keyboard tests on MacBook 0.7.79/103 now deliver raw/converted built-in fallback
  audio, STT, cleanup and completed paste paths: 3.878 s and 5.650 s recordings at
  12:30/12:31 Pacific. No sustained capture stall is established by this incident.
- Documentation-only 0.7.80/104 records the recovery; capture code is unchanged.
  Both Macs installed/restarted; strict signatures, installed/package hash, plist
  and whitespace checks pass. Repeated USB disconnect/reconnect
  and external-keyboard binding compatibility remain unverified.
- Current ledger and acceptance: `docs/macbook-microphone-capture-priority.md`.
  Preserve pre-existing handoff/audit/fallback changes. P1 follow-up remains for
  repeated USB route cycles; the reported built-in recording incident is recovered.

## Released — reliability stabilization, 0.7.78 build 102 (2026-10-26)

- Capture readiness now requires usable frames; missing/stalled audio and conversion,
  payload/finalization/read errors produce persistent actionable failure, with a safe
  restart action disabled while dictation or meeting work is active. Separate lifecycle
  locking prevents failed-start tap removal from deadlocking an in-flight callback.
- Quiet meetings no longer restart the microphone or use lossy part concatenation.
  Valid partial microphone and Phone/FaceTime audio survives other-source failure;
  partial-capture and backpressure warnings persist and appear in transcript views.
  OpenRouter meeting transport errors now enter the configured retry policy.
- Genuine voiced polite phrases survive the hallucination guard; HTTP errors omit
  response bodies. No provider fallback or persistent audio retention was introduced.
- Verification: 525 macOS + 21 VoxCore tests pass; seven dictation fixtures pass
  (quality 1.0, failure rate 0.0). Strict signature and installed/packaged SHA-256 match:
  `2fc197ba2e4885ebec9a2c345db0101a1aef686f554c1ada40cd74783dda807e`.
  Installed/restarted on Mini; microphone, hotkey and Accessibility startup pass.
  User confirmed successful insertion at 18:37 Pacific; logs show raw input callback,
  converted audio and completed transcription (1.94s audio, 4.318s processing).
- Public Sparkle 0.7.78 / 102 is published. Source `dbd4bb5`, tag/release
  `v0.7.78`, and appcast `86f2b81` are pushed. Anonymous DMG download matches
  signed SHA-256 `e0ec90c493813e63be7a834f7ef6309f82e842d40163d39db74fdbaddf7e37e2`.
  Raw and live feeds verify version/build, URL, signature, and 2,775,141-byte length.
  Pages deployment `40434274125` and source regression `40434200588` passed.
  Release Gate `40434254831` and appcast-head regression `40434275258` passed.
- Underlying intermittent hardware/framework trigger, prolonged USB/post-meeting soak,
  real partial meetings/network interruption, second-Mac update, and comparative
  Wispr/Glaido benchmarks remain unverified. Detection/recovery is not proof the
  underlying stall can never recur. Glaido decompilation is unavailable; bounded
  shipped evidence is recorded without claiming runtime or server behavior.
- Ledger: `docs/reliability-stabilization.md`; evidence:
  `docs/competitor-reliability-evidence.md`. Prior local handoff/audit notes preserved.


## Unreleased — next-phase planning, 0.7.77 build 101 (2026-10-14)

- `docs/transcription-next-phase.md` records eleven deferred items with explicit
  Not started states, priorities, dependencies, acceptance criteria and tests.
  Runtime feature work is not implemented by this documentation update.
- Recorded user confirmation that 0.7.76 produced “Testing 1 2 3.” on MacBook.
  OpenRouter meeting/live capture checks remain pending.
- Bundle identity advances solely to satisfy the unique production-deployment
  rule for this documentation change. 0.7.77 / 101 is installed/restarted on
  Mini and MacBook; build, strict signatures and installed/packaged binary hashes
  pass. Document links, all eleven deferred states and diff whitespace pass.
  No new runtime test or live meeting result is claimed. Public Sparkle remains
  0.7.75 / 99; this build is not pushed or published.


## Unreleased — OpenRouter meetings and digit sequences, 0.7.76 build 100 (2026-10-14)

- Meeting audio can explicitly use OpenRouter with its saved provider key and a
  separate configurable model, timestamped chunks and optional per-chunk speaker
  labels. Default model is `microsoft/mai-transcribe-2`; options default to `{}`
  for You/Other. Selection/key are captured at recording start. No fallback.
- Fixed additive normalization of consecutive digit words: “testing one two
  three” stays `Testing 1 2 3.` instead of becoming `Testing 6.`. The failing
  formatter and real-pipeline tests reproduced that exact transformation.
- Verification: 505 macOS + 19 VoxCore tests pass; seven dictation fixtures pass
  at quality 1.0/failure rate 0.0. Strict signatures and equal executable hashes
  verify installed 0.7.76 / 100 on Mini and MacBook. MacBook LaunchAgent restarted;
  OpenRouter is selected for meetings. Mini opened directly because its
  LaunchAgent was not loaded; hotkey, microphone and Accessibility startup pass.
- User confirmed live MacBook output “Testing 1 2 3.” on 2026-10-14. Actual
  OpenRouter meeting upload and repeated short speech/quiet-room smoke remain
  pending. Capture stalls and speech-gate rejection
  are separate unresolved observations; the gate and engine lifecycle are unchanged.
- Public Sparkle remains 0.7.75 / 99. This local build is not pushed/published.
  Ledger: `docs/transcription-reliability-status.md`. Wispr's shipped-client
  inspection is in `docs/wispr-flow-transcription-analysis.md`; its server-side
  formatter is unknown and the static analysis has bounded coverage.
- Next-phase work is documented in `docs/transcription-next-phase.md`: eleven
  deferred items with priorities, dependencies, acceptance criteria and verification.
  No implementation of those planned items is claimed.


## Microphone fallback presentation — 0.7.75 build 99 (2026-10-11)

- Unplugging the preferred USB input already restores the built-in microphone;
  live device-route metadata confirmed both disconnect and reconnect handling.
  Settings now shows the active built-in input as “automatic”, retains the
  preferred device for reconnect, and reserves warnings for no active fallback.
- Menu and tooltip wording now present built-in fallback as normal operation.
  Routing and capture logic are unchanged. Tests: 496 macOS + 17 VoxCore pass.
  Seven dictation fixtures pass. Production 0.7.75 / 99 is installed and
  restarted with strict signature and binary-match checks passing. Sparkle
  release is published with verified raw/live feeds and public signed DMG.
  Source `dedbbcb`, appcast `7451ee3`, and tag/release `v0.7.75` are pushed.
  Release Gate, source regression, and Pages deployment passed.
  Rendered-label smoke remains pending after native UI inspection timed out. See
  [the microphone presentation ledger](docs/microphone-input-status.md).

## Released — configurable services, 0.7.74 build 98 (2026-10-10)

- Service defaults are in `Sources/VoxCore/Configuration/service-defaults.json`.
  Environment overrides precede saved Settings and defaults; invalid routing or
  endpoints fail before upload. API keys remain in provider-specific Keychain items.
- Dictation, cleanup, and summary endpoints/models, timeouts, language,
  temperature, output budgets, retry policy, meeting chunk size, and audio
  price estimates are configurable. Cleanup and summaries default to following
  dictation; Mini's existing OpenRouter preference therefore applies to them.
  Meeting audio remains separately configured for Deepgram/OpenAI timestamp contracts.
- Settings exposes provider overrides and advanced service controls. Restart
  after changing meeting chunk size or retry delays; chunk size and offsets are
  snapshotted together. Global/project AGENTS rules prohibit hardcoded operational
  configuration and hidden cross-provider fallback.
- Mobile has provider/key/service controls too; generic iOS compilation passes,
  while physical-device smoke remains unverified. App Intent cleanup stays disabled.
- Final `swift test`: 496 macOS + 17 VoxCore tests pass. Seven dictation
  fixtures pass (quality 1.0, failure rate 0.0); generic iOS build passes and
  `git diff --check` passes. `./scripts/build-app.sh` installed 0.7.74 / 98;
  strict deep codesign passes and installed/packaged executable SHA-256 matches
  `dd4e6a2465176679023b4e2cbd84b7d1b584ea98cb079303a8e6f405b325001b`.
  LaunchAgent PID 60337 restarted with microphone permission, hotkey startup,
  Accessibility trust, selected input, and packaged config resource confirmed.
  Mini keeps OpenRouter dictation; cleanup/summary overrides are absent and
  follow that selection. Live spoken cleanup/summary and Settings editing smoke
  remain pending; mock request tests are not a live provider verification.
- Build 97 was assembled/installed
  during validation, but the LaunchAgent still ran the previous build; final
  changed state uses unique 0.7.74 / 98. Public delivery is now authorized.
- Source commits `4e9c6f6` and `6c49493` and tag `v0.7.74` are pushed.
  The signed DMG was mounted read-only and verified, including its service
  configuration resource. Its SHA-256 is
  `9af03cd50b9f8e5bdb7650a4e3be23e56a7c5da5ba8e89828c8c560a5ffeb658`.
  Sparkle signature verifies against the bundled public key; candidate/installed
  Mach-O UUIDs and designated requirements match. GitHub release is published; anonymous public DMG download matches the
  signed local DMG SHA-256. Raw main and live Sparkle feeds verify 0.7.74 / 98,
  URL, signature, byte length, and minimum macOS. Appcast commit `f9873b7`
  is pushed; GitHub Pages run `38093759410`, source Dictation Regression
  `38093725799`, and Release Gate `38093727131` passed. Appcast-head
  Dictation Regression `38093759671` also passed.
- Ledger: `docs/service-configuration-status.md`. Preserve pre-existing local
  handoff/audit/fallback notes. Completed changes are committed under the new
  global policy; pending manual smoke stays explicitly recorded. Every future
  Vox push must include matching Sparkle publication. The global/Dev instruction
  files are outside Git and cannot be committed in place.

## Released — USB microphone reconnect fix, 0.7.72 build 96 (2026-10-10)

- MacBook route metadata confirms BOYA mini 2 changed USB UID location from
  `100000` to `1100000` while retaining manufacturer, model, and interface `3`.
  Exact-only lookup kept the old preference disconnected until manual selection.
  At investigation time the BOYA was absent and built-in fallback was active.
- Shared input resolution now prefers the exact UID, then accepts only one USB
  input with the same Apple USB Audio manufacturer/model/interface identity.
  Ambiguous matches retain built-in fallback; Bluetooth and virtual inputs are
  never used for this recovery. The saved preference remains unchanged.
  Settings uses the same resolution for its picker and preferred-device status.
- `swift test`: 487 macOS + 13 VoxCore tests pass, including seven new USB
  identity/route regressions. Seven dictation fixtures pass, quality 1.0,
  failure rate 0.0. `git diff --check` passes.
- Deployment state: Deployed to Mini and MacBook as 0.7.72 / 96. Both installed
  executables match the packaged SHA-256, strict signatures pass, and their
  designated requirement matches the preceding release. Mini PID 23707 and
  MacBook PID 64466 restarted with mic permission, hotkey and Accessibility
  confirmed. The BOYA is absent; MacBook startup correctly uses built-in input.
- User explicitly requested Sparkle publication before later manual testing;
  this supersedes the pre-commit/live-smoke hold for this release. Source commit
  `6d356ed` and appcast commit `ec3d015` are pushed; tag/release `v0.7.72` exists.
  Public DMG SHA-256 is
  `f3ecdb09e11f20bd3ced930fff72d1caa7d33ffaa2e3e3b610176049b6824246`.
  DMG verification and Sparkle signature verification against the bundled
  public key pass; anonymous public download matches the packaged DMG.
  Raw and live Sparkle feeds verify 0.7.72 / 96, signature, DMG URL, and
  byte length. GitHub Pages deployment, Release Gate, and source/final-main
  Dictation Regression all passed. HEAD and origin/main match `ec3d015`.
- Physical MacBook reconnect and spoken dictation verification remain pending.
  Pre-existing local handoff/audit/fallback notes and the MacBook checkout's
  uncommitted work are preserved. This release stages only its source, tests,
  user documentation, version identity, and appcast.

## Open performance review — idle CPU spike (2026-10-09)

- User reported 30% or more CPU on AKsMini with Vox only in the menu bar;
  usage dropped before profiling. The captured workload was mostly idle,
  with subsequent measurements at 0–0.1% and one brief 1.6% burst.
- Foreground-app activation redraws the menu-bar icon even when its effective
  mode is unchanged. This path appeared in the sample, but is not established
  as the cause of the reported spike. Capture the next high-CPU interval
  before choosing a fix. Follow-up state: `Not started`.
- Evidence, review scope, and acceptance criteria are in
  [the audit finding](docs/codebase-audit.md#intermittent-idle-cpu-usage--2026-10-09).
  Documentation only; installed 0.7.71 / 95 was not changed or restarted.

## Released — 0.7.71 build 95 (2026-10-08)

- One Save API keys button saves all entered provider keys, skips blank fields,
  and reports success/failure per provider. Other settings save automatically.
- User confirms OpenRouter dictation on the MacBook works in 0.7.70.
- 480 macOS + 13 VoxCore tests and seven dictation regression fixtures pass.
- Installed /Applications/Vox.app 0.7.71 / 95; strict codesign and DMG verify
  pass. Installed/bundled executable SHA-256 matches. Restarted PID 11857;
  hotkey, mic permission, and Accessibility startup pass.
- Sparkle signature verifies against the bundled public key. GitHub release
  v0.7.71 is published; public DMG SHA-256 matches
  `5a39182d50991dd79416f93a90501e2cfd015c0ecf65e2cf509a86bfa31151c1`.
- Source commit f4b5280 and appcast commit dd6db4c are pushed. Raw and live
  GitHub Pages feeds verify version/build95, URL, signature, and DMG length.
  GitHub Pages deployment, Release Gate, and final-main Dictation Regression
  all passed. HEAD and origin/main match dd6db4c.
  Mac mini is locked, so rendered Settings/key-save smoke is pending
  on the MacBook. Personalization Save remains separate and unchanged.

## Released — 0.7.70 build 94 (2026-10-08)

- Optional OpenRouter dictation with GPT-4o Transcribe, a separate Keychain key,
  and Settings provider selection. Direct OpenAI remains the default. Cleanup,
  meeting summaries, and meeting transcription keep their existing providers.
- OpenRouter uses JSON audio input/output and sends transcription guidance via
  `provider.options.openai.prompt` (endpoint tag verified from the public API).
  MacBook spoken dictation reached HTTP 200 and completed paste at 18:57 UTC.
  User confirmed the follow-up message was recorded successfully. Actual
  provider prompt forwarding remains unconfirmed.
- Acceptance: correct endpoint/key/model, transcript-only JSON extraction,
  fail on invalid response, retain direct OpenAI model preference, install and
  restart a unique build. `swift test`: 478 macOS + 13 VoxCore tests pass;
  seven-fixture dictation regression passes (quality 1.0, failure rate 0.0).
- `./scripts/build-app.sh` installed `/Applications/Vox.app` 0.7.70 / 94;
  strict deep codesign passes and installed/bundled executable SHA-256 matches.
  LaunchAgent restarted as PID 3959; runtime confirms mic permission and
  hotkey startup. Existing Swift 6 Sendable warnings remain.
- User explicitly requested Sparkle publication before live OpenRouter smoke
  because the other system needs the update to test. This supersedes the prior
  pre-publication smoke hold. A later MacBook attempt reached HTTP 200/paste.
- Source commit `4720455` and appcast commit `7b2262e` are pushed to `origin/main`.
  GitHub release: https://github.com/andykumeda/vox/releases/tag/v0.7.70.
  Public DMG SHA-256: `8f44b972c8a7bb86c9ddb9ed8f710f7578b446f08f41a443b725c18626178b01`.
  DMG, strict codesign, and Ed25519 verification against the bundled public key
  pass. Candidate/installed Mach-O UUID and designated requirement match.
- Raw main and live GitHub Pages appcasts advertise 0.7.70 / 94; both match
  the signed DMG URL, length, and signature. GitHub Pages deployment passed.
  Downloaded public DMG was mounted read-only: app version/build and strict
  codesign verified. GitHub Release Gate, both Dictation Regression runs,
  and GitHub Pages deployment pass. HEAD and origin/main match `7b2262e`.
  The prepared, unpublished 0.7.68 feed entry was superseded by 0.7.70.
- Local handoff notes were not staged or pushed. Existing microphone-fallback
  ledger remains local; all installed microphone/silence code and tests are in
  the release. MacBook installation is verified as 0.7.70 / 94, with OpenRouter
  selected. Earlier attempts at 18:54 UTC returned 401 "Missing Authentication
  header"; controlled synthetic probes reproduce this wording with a malformed
  key and return "User not found" for a correctly shaped invalid key. SSH could
  not read the protected key (status 36); no key was exposed. After requesting
  re-save, the 18:56:48 UTC recording reached HTTP 200 at 18:56:59 and completed
  paste at 18:57:01 (~3.9s pipeline). User subsequently confirmed dictation works. Settings unplug/reconnect and silent-room smoke remain open.

## Current state — unreleased 0.7.69 build 93 (2026-10-05)

- Fn dictation now requires at least 0.28s of voiced frames within one run,
  bridging at most 40ms of quiet between frames. Quiet gaps do not contribute
  voiced time. Scattered handling/input noise can no longer accumulate across
  the clip to satisfy the existing total-energy guard. Meeting and iOS capture
  behavior are unchanged.
- The user reported empty Fn recordings in a silent room. Runtime metadata
  shows a 2.952875s clip with RMS 656.79 and 0.70s of aggregate voiced frames
  reached STT, while two shorter clips were skipped. Audio was already deleted;
  the exact noise pattern/cause is unconfirmed. The regression simulates
  fragmented energy with those aggregate values; it is not the original audio.
- `swift test` passes 474 macOS and 13 VoxCore tests, including three new
  sustained-run tests. Dictation baseline: seven fixtures, quality 1.0,
  failure rate 0.0; the separate dictation regression command also passes.
- `./scripts/build-app.sh` installed 0.7.69 / 93 at `/Applications/Vox.app`.
  Strict deep codesign verification passes; installed/built executable SHA-256
  matches. LaunchAgent PID 53334 restarted with microphone permission and
  hotkey startup confirmed. Live silent/spoken Fn checks remain pending.
  Changes remain uncommitted pending that smoke confirmation.
- Existing microphone-fallback work and prepared 0.7.68 / 92 appcast entry
  remain uncommitted and preserved. No public release or appcast change for 93.

## Current state — release candidate 0.7.68 build 92 (2026-09-30)

- A disconnected preferred dictation microphone now falls back only to an
  available built-in microphone. The preferred UID is retained; the route
  monitor restores it when it reconnects. A fallback notice appears in the
  menu and tooltip. System Default keeps its existing behavior; a Mac without
  an eligible built-in mic still fails safely.
- `swift test` passes 471 macOS and 13 VoxCore tests. The seven-fixture
  dictation regression passes with quality 1.0 and failure rate 0.0.
- Build 92 is installed on AKsMini and the MacBook. Strict codesign and DMG
  verification pass; the Apple Development designated requirement matches
  both previous installs. The DMG is signed for Sparkle.
- On the MacBook, BOYA mini 2 remains the preferred mic and is absent. Startup
  confirms built-in fallback, microphone permission, hotkey and Accessibility
  trust. Build 91 fallback dictation reached transcription/paste; build 92 live
  Settings unplug/reconnect and spoken smoke confirmation remain pending. The public appcast remains 0.7.59 / 83 until this candidate is
  published; the local appcast entry is prepared. No release commit/tag yet.
- Follow-up unplug test: runtime logs confirm automatic built-in fallback at
  15:43:14Z, followed by successful capture/transcription/paste. Some clips were
  rejected as silence; built-in input volume is 75%, so low system gain is not
  established as the cause. The user used no other audio application.
- Build 91 Settings retained a stale device list until Refresh. Build 92 listens
  to route reconciliation notifications, updates the list automatically, and
  shows the active input separately from the saved preferred selection. This
  display change needs live unplug/reconnect verification with Settings open.
- See [fallback release ledger](docs/microphone-fallback-release.md).

## Current state — unreleased 0.7.66 build 90 (2026-09-26)

- Prose dictation now inserts comma grouping in standalone numbers of at least
  five digits (`300000` and `three hundred thousand` → `300,000`). The final
  dictation pipeline reapplies grouping after Smart Cleanup so punctuation-only
  cleanup cannot strip it. Command mode and identifiers, versions, and years
  retain their existing formatting.
- The focused number, postprocessor, and pipeline tests pass. `swift test`
  passes 467 macOS and 13 VoxCore tests. The seven-fixture dictation regression
  passes with quality 1.0 and failure rate 0.0.
- This is an unreleased local build; the public Sparkle appcast remains
  0.7.59 / build 83. Build 90 is installed at `/Applications/Vox.app`; its
  executable matches the built app by SHA-256, strict code-sign verification
  passes, and the LaunchAgent restarted as PID 66374 with microphone permission
  and hotkey startup confirmed. A live spoken smoke for the reported number
  remains unverified.

## Current state — unreleased 0.7.65 build 89 (2026-09-24)

- The linked `andy-writing-style-guide.md` exists, is readable, and includes
  sentence-initial “And” guidance. Live dictation at 15:36 UTC had Smart
  Cleanup enabled; there was no linked-file fallback error for that run.
- The pipeline gap: the existing cleanup guard rejected only *new*
  sentence-initial “And” in the LLM candidate. One already present in
  post-processed STT could pass through, regardless of the style prompt. Prose
  formatting now joins `. And …` to `, and …` or removes a leading `And`
  before a full sentence. The cleanup guard remains in place.
- This is an unreleased local build. Public Sparkle remains 0.7.59 / build 83.
- `swift test` passes 466 macOS and 12 VoxCore tests; the seven-fixture
  dictation regression reports quality 1.0 and failure rate 0.0. Build 89 is
  installed at `/Applications/Vox.app`, its executable matches the built app by
  SHA-256, strict code-sign verification passes, and LaunchAgent PID 91866
  started with hotkey and microphone permission confirmed. The reported
  recording's raw text and a new spoken smoke have not been verified.

## Current state — unreleased 0.7.64 build 88 (2026-09-24)

- Prose formatting now renders small-number alternatives and ranges as digits
  (`around four or five` → `around 4 or 5`, `between four and five` →
  `between 4 and 5`). A bare clock time at a clause end also uses digits
  (`meet at four` → `meet at 4`); ordinary small counts remain words.
- The change is local formatting after speech-to-text. The public Sparkle
  appcast remains at 0.7.59 / build 83; this build is unreleased.
- `swift test` passes 465 macOS and 12 VoxCore tests. The seven-fixture
  dictation regression passes with quality 1.0 and failure rate 0.0. The
  installed `/Applications/Vox.app` is version 0.7.64 / build 88, passes
  strict code-sign verification, and matches the built executable by SHA-256.
  The LaunchAgent restarted successfully as PID 89155 with hotkey startup and
  microphone permission confirmed in the log. The exact spoken phrase has not
  been manually dictated through the installed app yet.

## Current state — unreleased 0.7.63 build 87 (2026-09-22)

- Project root: `/Users/andy/Dev/vox` on `AKsMini`; branch `main`.
- Public Sparkle remains `0.7.59` / build `83`. Unreleased `0.7.63` / build
  `87` continuously monitors Core Audio route changes and restores the pinned
  input by persistent UID when macOS or a conferencing app changes the default.
  The implementation avoids redundant writes, re-resolves the UID after device
  reconnects, retries boundedly if Core Audio rejects a selection while the
  route settles, and still refuses to fall back when the pinned mic is unavailable.
- The incident was reproduced before the fix: Vox retained the AT2020USB-X UID,
  but switching output after a Teams session left the OontZ Bluetooth hands-free
  route as macOS's default 8 kHz input. The earlier launch/pre-record assertions
  did not repair the visible system route between recordings.
- Five focused route-monitor regressions pass, including debouncing, bounded
  retry, no-op when already pinned, and no fallback when unavailable. `swift
  test` passes 463 macOS + 12 VoxCore tests; the seven-fixture dictation baseline
  reports quality `1.0` and failure rate `0.0`.
- Build 86 first proved the live repair. Final build 87 is installed and running
  as PID `45375`; strict code-sign verification, microphone permission,
  Accessibility trust, and hotkey startup pass. The live output transition
  AT2020USB-X → OontZ preserved AT2020USB-X as input. A forced recreation of the
  bad state then made OontZ's 8 kHz input the macOS default; the same Vox PID
  immediately restored AT2020USB-X and logged the route-event repair. OontZ
  remains the selected output and AT2020USB-X the selected input.
- Whole-codebase cleanup and documentation review are tracked in
  [the audit ledger](docs/codebase-audit.md). The worktree started clean at
  `1fee68d`; the source cleanup and documentation changes have been reviewed.
- Removed obsolete UI, synchronous paste, retained-audio, placeholder, and
  test-only paths. Fixed first-use dictionary persistence, number overflow, and
  Unicode capitalization crashes. `swift test` passes 458 macOS + 12 VoxCore
  tests; the seven-fixture dictation regression and generic iOS build pass.
- GitHub's Swift 6.0.3 runner initially rejected two trailing argument-list
  commas accepted by the local Xcode 27 compiler. The compatibility syntax was
  corrected in the meeting-session tests and the Dictation Regression workflow
  was rerun rather than treating the failed check as a product regression.
- The ledger records open paste-concurrency, silent-meeting upload, provider
  stream, and iOS lifecycle findings. These were not silently treated as fixed.
- iOS remains a Focused MVP with the physical Notes keyboard → host → return →
  one-time insertion gate still open; see [Mobile/README.md](Mobile/README.md).
- Realtime inline typing remains deferred to
  [the next-phase design](docs/realtime-typing-next-phase.md).

## Release and deployment history

The entries below are dated evidence from earlier work. Version numbers,
“unreleased” labels, test counts, and pending checks describe each historical
snapshot; the current state above and the audit ledger take precedence.

## Released 0.7.59 build 83: recover route changes and low pinned-mic gain

- Switching the macOS output to the 44.1 kHz OontZ Bluetooth device and then
  pressing Fn reproduced a recorder failure while the AT2020USB-X remained the
  pinned 48 kHz input. This occurrence did not crash: Core Audio rejected the
  first `kAudioOutputUnitProperty_CurrentDevice` selection with OSStatus
  `1852797029` (`'nope'`), Vox played the error cue, and the same PID remained
  running.
- The existing route recovery handled transient tap-install and engine-start
  failures only after pinned-device selection succeeded. Selection now gets
  two bounded retries after 50 ms and 150 ms engine-settling intervals. Vox
  still fails safely instead of falling back to another microphone.
- The failed live retry exposed a separate cause: the AT2020USB-X system input
  level was 25%, producing a valid but floor-level recording that Vox correctly
  rejected as silence. Webex can mask that condition with automatic gain during
  a meeting while the underlying system level remains too low afterward.
- Before recording with a pinned microphone, Vox now checks its writable Core
  Audio input-volume control. A level below 70% is restored to 75%; a healthy
  level or a device without software gain remains untouched. The same guard is
  applied if route recovery has to reselect the microphone.
- Focused regressions cover initial pinned-device rejection, low-gain recovery,
  and preservation of an existing healthy level. `swift test` passes with 479
  macOS tests and 12 VoxCore tests; dictation regression passes with quality
  `1.0` and failure rate `0.0`.
- Build 83 / version 0.7.59 passed the decisive low-gain smoke after setting the
  AT2020USB-X to 25%: Vox read 24.7%, restored it to 74.5%, captured 4.64 s with
  RMS 1627 and 3.1 voiced seconds, received HTTP 200 transcription, and pasted
  13 words in 2.97 s. A second dictation succeeded without changing the
  now-healthy level. PID 97947 remained stable throughout.
- The candidate and installed app share Apple Development team `852LS98PQ9`
  and the same designated requirement. Strict codesign and `hdiutil verify`
  pass. The 2,684,511-byte DMG has Sparkle EdDSA signature
  `tjxvMGhC75yzh/tIlKsnH91pa09M0CFWh6bUu7FLvFAZo9kLLuX7x5mkFgygzq46PwAL94fAOJxtdWlYhuj3DQ==`
  and SHA-256 `a40faf07b851bae32207e21e3ea18330d3d2fccbb06cb1407cc74c2dfd68eb78`.
- Tag `v0.7.59`, the GitHub release, and the public GitHub Pages appcast are
  published. An anonymous download reproduced the expected byte length and
  SHA-256, and `hdiutil verify` passed on that downloaded asset.

Last updated: 2026-09-18

## Unreleased: reject invented semicolons in Smart Cleanup

- Smart Cleanup now preserves an existing semicolon but fails open to the raw
  transcription if the cleanup model introduces a new one. The base prompt
  states the same preference because semicolons are extremely rare in the
  user's pre-2025 writing corpus.
- Smart Cleanup also fails open if it creates a new sentence beginning with
  “And”; an existing sentence-initial “And” remains literal.
- Focused regressions cover both rejection of an invented semicolon and
  preservation of an existing one, plus rejection of a cleanup-introduced
  sentence-initial “And”. Build 81 / version 0.7.57 is the unreleased local
  production deployment; it is not in the public appcast.

Last updated: 2026-09-15

## Released 0.7.56 build 80: preserve context around unfinished corrections

- A live 37-word dictation containing an unfinished clause followed by
  `scratch that, …` was delivered as only the 11-word replacement. The running
  process predated the installed 0.7.54 executable, so it had not loaded the
  newer omitted-word guard even though the installed binary contained it.
- Prose correction handling now treats a comma, dash, or ellipsis immediately
  before `scratch that, …` as an unfinished clause marker. It rolls back only
  to the nearest earlier clause boundary and retains the established sentence
  context; ordinary whole-sentence `scratch that` behavior is unchanged.
- The exact retained raw transcript is covered through the public cleanup
  interface. The first build 79 live smoke transcribed the pause as commas and
  therefore preserved the correction words; that exact production variant and
  an em-dash variant are now regressions in build 80.
- The required second installed build 80 spoken-correction smoke passed and is
  accepted as the manual pre-commit gate. Full verification passes: 471 macOS
  tests and 12 VoxCore tests, plus dictation-regression quality `1.0` and
  failure rate `0.0`.
- The packaged and installed app share Apple Development team `852LS98PQ9`
  and the same designated requirement. Strict codesign and `hdiutil verify`
  pass. The 2,677,640-byte DMG has Sparkle EdDSA signature
  `oyXSu1CDkmJDgWfFxP+dA4XpK/Xbvh0uceXBTxsfqU6VCQ/W1+Rej94KUSKzE50EHZJmIdGDUzbkmxOZM78NBQ==`
  and SHA-256 `7db312823429d3d62dc16f05c42cbe62fd0e5bca1835a7bd042e02dcd925e0a3`.
- Real-time inline typing is intentionally deferred to the next phase. Its
  hybrid preview/final architecture, fail-closed Accessibility ownership,
  fallbacks, privacy rules, and acceptance matrix are recorded in
  `docs/realtime-typing-next-phase.md`; no realtime behavior ships in 0.7.56.
- Release commit `77023fd` and tag `v0.7.56` are pushed. GitHub release,
  raw appcast, and GitHub Pages appcast expose `0.7.56` build `80`; the
  anonymous DMG download returns HTTP 200 with the expected 2,677,640-byte
  length and hosted SHA-256 digest. The installed app was restarted from
  `/Applications/Vox.app`; its executable matches the packaged app, the
  AT2020 input remains pinned, and hotkey startup, microphone permission, and
  Accessibility trust all verify.

Last updated: 2026-09-15

## Released 0.7.54 build 78: survive output-device changes before dictation

- Changing the macOS output device and immediately pressing the record hotkey
  could crash Vox in `AVAudioNode.installTap`; launchd then restarted Vox and
  the normal launch-time Dashboard made the failure look like a Dashboard
  hotkey action.
- The pinned-input path must pass the selected USB device's hardware format to
  `installTap`; using the output graph's live native format avoids the exception
  but fails engine startup when the USB input is 48 kHz and Bluetooth output is
  44.1 kHz.
- Live testing of intermediate builds 75 and 76 proved that native tap-format
  selection prevented the crash and Dashboard relaunch, but AVAudioEngine could
  not start the 48 kHz USB input against the Bluetooth output's 44.1 kHz graph.
  The pinned hardware format is therefore still required.
- A small Objective-C boundary now converts AVAudioNode's otherwise-uncatchable
  `installTap` format-mismatch exception into a normal Swift error. Vox can
  safely reset the engine, reselect the pinned USB input, and retry with that
  device's authoritative hardware format instead of aborting the process.
- Focused regressions cover the exact first-tap rejection and pinned-device
  reselection. Intermediate build 77 passed the literal BenQ output switch →
  immediate Fn recording gate with the AT2020 pinned: the PID remained stable,
  audio reached the tap, and transcription/paste completed. Build 78 contains
  the same runtime code plus synchronized user Help and passed a post-install
  AT2020 recording smoke with OontZ restored as the default output.
- Verification: 468 macOS tests and 12 VoxCore tests pass; the dictation
  regression reports quality `1.0` and failure rate `0.0`; strict codesign and
  `hdiutil verify` pass. The 2,677,072-byte DMG is signed for Sparkle with EdDSA
  signature `QN3Es5t8dusd6TlCVc4sJlKI9C0R6GbZYY9ck25Bsw67vPZF6vTLm0Uih1pEWGbNWgFwnaz8euue1uMvzFMnBg==`.
- GitHub release `v0.7.54`, the raw GitHub appcast, and the GitHub Pages Sparkle
  feed all expose build 78. The hosted DMG SHA-256 is
  `ed1083949fa4347dc9291aea3514cab3e9adb446c3913fe3550b58253802398d`.

## Unreleased 0.7.50 build 74: enforce pinned input and preserve dictated words

- A pinned microphone is now reasserted as macOS's default input at Vox launch
  and immediately before each dictation, in addition to AVAudioEngine binding.
- Smart Cleanup now fails open whenever its response removes any dictated word;
  punctuation and capitalization changes remain allowed. This prevents the
  observed raw 14-word transcript from becoming an 8-word delivered result.
- Build 74 is installed and running locally. `swift test` passes; live input
  route and transcription smoke remain required on the affected Mac.

Last updated: 2026-09-14

## Released 0.7.49 build 73: require literal prose transcription

- The latest reported recording showed the disputed sentence in raw STT, before
  Smart Cleanup. Prose transcription was still receiving editorial guidance
  about sentence structure, numbers, and polished formatting.
- The prose STT prompt now requires literal audio-supported wording and forbids
  inference, implied-thought completion, summaries, paraphrases, answers, and
  added conclusions. Formatting remains the responsibility of post-processing.
- Added a regression for the non-interpretive prompt contract. Full suites pass:
  466 macOS tests plus 12 VoxCore tests, and the dictation regression passes
  with quality score `1.0` and failure rate `0.0`.
- Build `73` was installed and manually smoke-tested. The raw history entry for
  `When I went to the store just now I saw Bob at the park` remained literal;
  the final text only added the expected comma. A second test with the spoken
  causal clause preserved `so he's in town` without inventing it.
- The signed Sparkle DMG is published in GitHub release `v0.7.49`, and both raw
  GitHub and GitHub Pages appcasts expose the new item.

## MacBook Pro post-0.7.48 recovery: restore macOS trust grants

- After installing 0.7.48 / build 72 on the MacBook Pro, Vox launched and
  retained microphone access, but macOS had removed the app from Accessibility
  and Input Monitoring. `AXIsProcessTrusted=false` and no `Fn press` events
  reached the hotkey monitor; this made recording cues and dictation appear
  dead.
- Resetting the stale Accessibility and `ListenEvent` approvals, adding
  `/Applications/Vox.app` back to both System Settings → Privacy & Security →
  Accessibility and Input Monitoring, then restarting Vox restored dictation.
- For future signed updates on this MacBook, verify both trust-list entries
  before investigating audio. A real Fn recording completed successfully after
  the grants were restored.

## Released 0.7.48 build 72: infer exported writing style from raw dictation

- Writing-voice export now uses raw prose dictation transcripts as its primary
  style corpus. Final delivered text remains limited to raw-to-final cleanup
  comparisons, preventing the cleanup provider's choices from becoming a
  feedback loop for users who do not already have a style guide.
- Local meeting segments remain optional supplemental evidence; remote and
  unattributed segments continue to be excluded.
- Added a regression proving that a long raw dictation, rather than a short
  processed result, determines the exported sentence-style observation.
- Focused and full suites pass: 466 macOS tests plus 11 VoxCore tests. The
  dictation regression passes with quality score `1.0` and failure rate `0.0`.
- `0.7.48` / build `72` is installed at `/Applications/Vox.app`, the LaunchAgent
  is running it, and strict codesign verification passes. The signed DMG is
  published in GitHub release `v0.7.48`, and both raw GitHub and GitHub Pages
  appcasts expose the new item.

## Unreleased 0.7.47 build 71: preserve dictated meaning and approximate prices

- A live dictation asking for the 40th day after September 15 was transcribed
  as an assistant answer. The existing cleanup defenses rejected large
  expansions and recognizable refusal/meta-response phrases, but a concise
  factual answer remained within the `input words + 2` allowance and passed.
- Smart Cleanup now enforces a deletion-only lexical contract. It may remove or
  rearrange dictated words and adjust punctuation/capitalization, but if the
  cleanup response introduces any word—or repeats a word more times than it
  appeared in the input—Vox discards the response and fails open to the
  pre-cleanup transcription. The LLM prompt states the same constraint.
- The exact question-to-answer regression first failed, then passed after the
  guard was added. Focused cleanup tests pass, `swift test` passes 465 macOS
  tests plus 11 VoxCore tests, and `./scripts/run-dictation-regression.sh`
  passes with quality score `1.0` and failure rate `0.0`.
- The reported question was repeated live with Smart Cleanup enabled on the
  deployed `0.7.46` / build `70`; Vox pasted the question instead of answering
  it, confirming that runtime gate.
- Vox's prose number normalizer previously converted the approximate phrase
  `a few hundred dollars` into the awkward `a few $100` because all currency
  quantities shared the exact-price rule. Approximate `a few` dollar scales now
  remain conventional words (`hundred`, `thousand`, `million`, or `billion`),
  while exact amounts such as `one hundred dollars` still become `$100`. The
  transcription prompt states the same distinction.
- The focused number/postprocessor tests pass, including preservation of exact
  `$100`; the full-suite and dictation-regression results above include this
  currency fix.
- `0.7.47` / build `71` is an unreleased production deployment. Live dictation
  confirmed `It should cost a few hundred dollars.` remains in that idiomatic
  form rather than becoming `a few $100`. Both runtime gates are complete.

## Released 0.7.45 build 69: pin dictation and remove recording delays

- Settings now lists live Core Audio input devices and can persistently pin
  dictation to one device UID. Before every recording, Vox explicitly binds the
  engine to that device. If the pinned mic is disconnected, Vox reports an
  error rather than silently falling back to another input.
- This fixes a reproduced AT2020 USB / OontZ Bluetooth race. Playing the start
  cue woke the 44.1 kHz Bluetooth output; the input node briefly reported the
  Bluetooth mic at 8 kHz before Core Audio restored the 48 kHz USB input. The
  resulting tap/hardware mismatch failed engine startup with `-10868`.
- The first deployed iteration proved that device binding alone was
  insufficient: `AVAudioEngine` kept a stale 44.1 kHz graph after binding the
  48 kHz AT2020. The pinned path now reads the selected device's authoritative
  nominal sample rate and channel count directly from Core Audio and applies
  that exact format to the input tap, as required by `AVAudioInputNode`.
- Every visible Settings control was traced to its runtime consumer. Stale
  mode/meeting hotkey descriptions were corrected, the meeting-only Screen
  Recording permission was clarified, and cached controls now reload their
  persisted values whenever Settings reappears.
- Unpinned recorder startup still detects a native-format transition, rebuilds
  the converter and tap, and retries once. A failed start no longer makes the
  Fn hotkey permanently inert; the error state accepts a fresh attempt.
- A live first-recording trace showed the initial start cue blocking for 3.221
  seconds while the Bluetooth output woke; later starts reached the recorder in
  18-116 ms. Vox now prepares the configured start cue on a background queue at
  launch and reuses that prepared player for the first Fn press, while retaining
  cue-before-microphone ordering.
- A second live press arrived while the first recording was still in Smart
  Cleanup and was silently rejected by the `.transcribing` menu state. Dictation
  capture can now restart immediately while earlier pipelines continue; each
  pipeline retains its own mode/verbatim state, and an older completion cannot
  overwrite the icon state of a newer recording.
- The menu now ends with **Quit Vox**. A normal quit exits successfully, so the
  crash-only LaunchAgent does not reopen the app.
- Repeated Keychain prompts were reproduced and traced to all three Vox items:
  transcript encryption during startup recovery, OpenAI during background
  warmup, and Deepgram when Settings evaluated the meeting provider. Despite
  choosing **Always Allow**, the self-signed `vox-dev` app accumulated only
  per-build `cdhash:` partitions (156, 63, and 12 historical hashes) and no
  stable team partition. The build now prefers an Apple-issued team identity;
  a signed throwaway probe confirmed macOS records `teamid:852LS98PQ9`.
  Team-signed build 68 required one targeted Accessibility/Input Monitoring
  reset and re-grant, then relaunched with all three Keychain reads immediate
  and no password prompts.
- Focused regressions cover pinned selection order, unavailable-device refusal,
  8-to-48 kHz startup recovery, preference persistence, and error-state retry.
- Verification: `swift test` passes 459 macOS tests plus 11 VoxCore tests;
  `./scripts/run-dictation-regression.sh` passes with quality score `1.0` and
  failure rate `0.0`. The initial `0.7.43` / build `63` deployment confirmed the
  stale 44.1/48 kHz graph failure. Build 66 then passed a live four-recording
  sequence, including presses while older Smart Cleanup pipelines were still
  active, with the AT2020USB-X pinned and Bluetooth output active. Team-signed
  build 68 also passed two immediate recordings with the second capture opening
  while the first pipeline was still active; a subsequent quit/relaunch had no
  Keychain prompts and retained hotkey, Accessibility, and microphone access.
  Build 69 then changed the executable CDHash again and launched with Keychain
  warmup in 6 ms, `AXIsProcessTrusted=true`, microphone granted, and the hotkey
  listener active. All three Keychain items contain `teamid:852LS98PQ9`.
- Release verification: the installed and packaged executables match SHA-256
  `07581378b30f3955b30c2f9bd1ae11a1ca1823819cc8088322f314b22d35a6ff`;
  nested `codesign --verify --deep --strict` passes; `hdiutil verify` passes;
  the 2,670,909-byte DMG verifies against Sparkle EdDSA signature
  `Af6hRyAV7Tn2bhuophNhsV8TFt8ocFLrZebF8ALSOqgHasA8aOaRzkoySqwurzJtaCJEq/D31ixRD6bfsnNfCw==`.
- `0.7.45` / build `69` is the public Sparkle release replacing `0.7.38` /
  build `58`.

## Unreleased 0.7.42 build 62: exact symbol substitutions and meeting transcript copy/export

- Standalone symbol-only dictionary substitutions now remain exact in prose.
  In particular, Whisper's `Tilde.` output becomes the configured `~` rather
  than inheriting or regaining a sentence period. Inline uses still preserve
  normal sentence punctuation, such as `Use tilde.` becoming `Use ~.`.
- The selected-meeting toolbar now has a prominent **Copy Transcript** action
  for clipboard-ready plain text. The existing plain and timestamped file
  exports remain available under the clearer **Export…** menu.
- Verification: the focused regressions pass, and `swift test` passed 451
  macOS tests plus 11 VoxCore tests with dictation-regression quality score
  `1.0` and failure rate `0.0`. A later standalone regression-script run was
  blocked by unrelated in-progress tests added to the worktree after that clean
  run (`MenuBarControllerTests` expects a source member not yet present); those
  files are preserved and excluded from this batch.
- Live UI smoke on the initial build confirmed the Copy Transcript and Export…
  controls against a saved meeting: copy produced a non-empty 25,003-byte
  clipboard value, both export formats appeared, and Plain Text opened the
  native Save panel (cancelled without writing a file). That first `0.7.41` /
  build `61` install also picked up unrelated in-progress source edits that
  arrived in the shared worktree before compilation, so it was superseded by a
  clean isolated build from commit `bc32c82`.
- `./scripts/build-app.sh` built and installed `0.7.42` / build `62` from an
  isolated worktree at `bc32c82`. The installed executable matches that build's
  SHA-256 (`e16b3b07a100d75fdc9aabd153e0bdbca5f8c5c6721a6c52cef0da3e0de172b6`),
  and launchd is running the installed app. Public Sparkle remains `0.7.38` /
  build `58`.

## Unreleased 0.7.40 build 60: preserve dictated capability requests

- A live dictation asking to create a cover letter PDF was transcribed correctly,
  but Smart Cleanup interpreted it as a prompt and replaced it with "I'm unable
  to create PDFs or downloadable files." The assistant-response guard recognized
  several refusals but did not recognize the "I'm unable to ..." capability form.
- Cleanup now rejects that response form and fails open to the dictated text. The
  guard still permits the same wording when it was itself dictated.
- Regression coverage reproduces the cover-letter request and assistant refusal.
- Verification: `swift test` passes 446 macOS tests plus 11 VoxCore tests;
  `DictationRegressionTests` passes with quality score `1.0` and failure rate
  `0.0`. `./scripts/build-app.sh` installed the new identity, the installed and
  built binaries have matching SHA-256 hashes, and the LaunchAgent is running
  `/Applications/Vox.app/Contents/MacOS/vox`. The live cover-letter dictation
  was repeated successfully, confirming the deployed fix.
- `0.7.40` / build `60` is an unreleased local deployment; public Sparkle remains
  `0.7.38` / build `58`.

## Unreleased 0.7.39 build 59: restore start-recording cue and make sounds configurable

- Start recording played `Tink` *after* `AVAudioEngine` began capture. macOS
  mutes system sounds while an input stream is running, so the start cue was
  silent even though `NSSound.play()` returned true; the stop cue still worked
  because it plays after `recorder.stop()`. The start cue now plays before the
  mic opens, and `SoundPlayer` loads an independent copy from
  `/System/Library/Sounds` instead of stopping the shared `NSSound(named:)`
  cache.
- Settings → Sounds lets the user pick start, stop, and error alerts from the
  built-in macOS sounds (or None), with a preview button.
- Verification: `swift test` passes 445 macOS tests plus 11 VoxCore tests.
  Manual Fn start/stop smoke is required after the deployed build is used.
- `0.7.39` / build `59` is an unreleased local deployment; public Sparkle
  remains `0.7.38` / build `58`. `./scripts/build-app.sh` installed that
  identity and the LaunchAgent was restarted.

## Released 0.7.38 build 58: prevent input-format tap crashes and improve start cues

- AudioRecorder now installs its input tap with the node's live native format
  (`format: nil`) instead of a format queried before installation. This avoids
  AVAudioEngine's uncaught Objective-C format-mismatch exception during device
  renegotiation; recent crashes showed 8 kHz, 44.1 kHz, and 48 kHz inputs.
- SoundPlayer retains the active NSSound and falls back to the system beep when
  a named cue is unavailable, so successful recording starts have a reliable
  audible cue. A start that fails before engine startup still emits the error
  cue rather than the start cue.
- Verification: `swift test` passes 438 macOS tests plus 11 VoxCore tests.
  Manual hotkey/audio smoke remains required after the deployed build is used.
- Public Sparkle release: `0.7.38` / build `58`; the signed DMG, GitHub release,
  and appcast use this identity.
- Release cleanup note: an initial `git add -A` staged the accumulated Mobile,
  VoxCore, UI, tests, and docs work together with the audio fix. The commit was
  correctly refused because that broad staged set had not been explicitly
  reconciled. Future releases must inspect and stage an allowlist; local Xcode
  user state is excluded and remains untracked.

## Unreleased 0.7.37 build 57: import-ready personal writing-voice skill

- Replaced the brief statistical writing-style export with a self-contained
  `SKILL.md` intended for Codex, Claude, and other instruction-aware apps. It
  includes skill metadata, trigger scope, before-composing rules, professional,
  casual, spoken, and reflective registers, sentence and punctuation guidance,
  raw-vs-final cleanup observations, purpose-specific structures, reusable
  prompts, final checks, and evidence boundaries.
- The guide uses only attributable user text: prose dictations and explicitly
  local-mic meeting segments. Command dictations and remote or legacy
  unattributed meeting speech are excluded so another participant's language
  cannot be learned as the user's voice. Transcript excerpts are never copied
  into the export.
- Personalization explains that users who already have a writing-voice skill can
  link it instead of generating another. The UI and Help provide a practical
  sample guideline: about 100 prose dictations for a rough first pass, and about
  500 prose dictations or 10,000–15,000 attributable words across varied
  contexts for a relatively accurate guide.
- Verification: `swift test` passes 438 macOS tests plus 11 VoxCore tests;
  `./scripts/run-dictation-regression.sh` passes with quality score `1.0` and
  failure rate `0.0`. `./scripts/build-app.sh` installed `0.7.37` / build `57`,
  the LaunchAgent is running that identity, and the installed binary matches the
  built binary. A live save-panel smoke exported a 210-line, 1,700-word skill
  from retained history with valid frontmatter, all intended guide sections,
  no transcript excerpts, and explicit exclusion of remote/unattributed meeting
  speech; the temporary test export was removed afterward. Public Sparkle
  remains `0.7.34` / build `54`.

## Unreleased 0.7.36 build 56: encrypted transcript history and ephemeral audio

- Dictation and meeting transcript files now use authenticated AES-256-GCM
  encryption with a per-install key stored in macOS/iOS Keychain. Existing
  plaintext JSON is deleted only after the encrypted replacement decrypts and
  decodes successfully.
- Dictation history retains exact raw STT plus final delivered text; meeting
  history retains raw provider segments, final segments, and summaries. The UI
  exposes raw-vs-final comparisons without retaining audio.
- Dictation WAVs and every meeting audio artifact are deleted after terminal
  processing; startup recovers interrupted sessions and removes crash leftovers.
- Personalization can link a security-scoped Markdown style file that is read
  and sent to the configured OpenAI cleanup provider for every eligible request.
  Writing-style export derives an import-ready `SKILL.md` for Codex, Claude,
  or another instruction-aware app without copying transcript bodies into the
  file. Remote/unattributed meeting speech is excluded from voice evidence.
- Security review hardened Keychain failures and concurrent first-use creation,
  verifies encrypted candidates before replacing the prior store, retries
  deletion of leftover plaintext, and sweeps orphan meeting audio without
  depending on successful transcript decryption.
- Settings navigation now logs its source, starts on Home, and accepts only
  explicit menu/sidebar routes. This hardens the path associated with reports
  of Settings appearing during later dictations; live recurrence monitoring is
  still required because the original popup was not deterministically reproduced.
- Verification completed: `swift test` passes 436 macOS tests plus 11 VoxCore
  tests; `./scripts/run-dictation-regression.sh` passes with quality score `1.0`
  and failure rate `0.0`; and the generic iOS 18 device build succeeds without
  code signing. The independent security review's high/medium findings were
  fixed and covered by focused migration/orphan-audio tests.
- `./scripts/build-app.sh` installed unreleased `0.7.36` / build `56`, and the
  LaunchAgent is running that identity. Live migration produced one encrypted
  dictation envelope and 63 encrypted meeting envelopes, with zero plaintext
  history files remaining. Startup removed 2,046 dictation WAVs and all meeting
  M4A/chunk artifacts; post-launch counts are zero.
- Manual spoken dictation/paste, a real meeting capture, linked-file panel flow,
  style export save-panel flow, and multi-recording Settings-popup monitoring
  remain unconfirmed. Do not commit until those privacy and OS-integration smoke
  tests pass. Public Sparkle remains 0.7.34 / build 54.

### Speech-to-text provider to revisit

- Google recently introduced `gemini-3.5-transcribe`, a dedicated transcription
  model with automatic language detection, custom vocabulary, word-level
  timestamps, speaker diarization, and smart formatting. Google's current
  estimate is approximately `$0.005` per audio minute including estimated text
  output, compared with the approximately `$0.006` per minute documented for
  Vox's default `gpt-4o-transcribe`.
- This is a benchmark candidate, not yet a confirmed replacement. Compare it
  with `gpt-4o-transcribe` on representative private dictation and meeting
  samples, measuring names, technical terms, numbers, punctuation, latency,
  diarization, and actual cost.
- The Google API still receives the audio. Confirm the paid/free-tier data-use
  setting and provider-retention behavior before enabling it as a default in a
  privacy-focused build. If selected, preserve the raw provider result before
  cleanup so the existing raw-versus-final history remains meaningful.

## Unreleased 0.7.35 build 55: iPhone MVP and shared VoxCore

- Added an iOS 18+ host app and `Vox Keyboard` extension under `Mobile/`. The
  host app owns microphone capture, API credentials, transcription, cleanup,
  history, and dictionary editing; the keyboard remains a normal QWERTY
  keyboard and exchanges only scoped request state and completed text through
  `group.com.andykumeda.vox`.
- Added a UUID-scoped, persisted `MobileDictationExchange` state machine. It
  rejects stale transitions, consumes a matching result once, and expires
  insertable results after two minutes so an older transcript cannot appear in
  a newer field.
- Extracted portable transcription, silence gating, text shaping, cleanup,
  dictionary, keychain, and logging code into `VoxCore`. The existing macOS
  executable imports that module through a compatibility export, while the iOS
  project consumes it as a local Swift package.
- Generic iOS device build succeeds without code signing. Physical-device
  install, the host-app launch from the keyboard, background transcription,
  insertion across third-party apps, Full Access behavior, and secure-field
  fallback remain mandatory manual checks. This host currently has an Xcode 27
  beta CoreDevice/CoreSimulator service-version mismatch, so it could not
  discover a simulator or attached iPhone during this work.
- Verification: `swift test` passes 423 macOS tests plus 8 VoxCore tests;
  `./scripts/run-dictation-regression.sh` passes with quality score `1.0` and
  failure rate `0.0`. `0.7.35` / build `55` is an unreleased local deployment;
  the public appcast remains `0.7.34` / build `54`.

## Released in 0.7.34: preserve dictated wording and honor profile triggers

- Smart Cleanup now fails open when its LLM response adds more than two words
  beyond the transcription, preventing an interpretation from replacing the
  dictated text.
- Profile syntax such as `Additional trigger: “rather”, “or rather”` is wired
  into deterministic correction handling. Comma-joined `scratch that` phrases
  now remove the prior attempt while preserving the replacement clause.
- Public Sparkle release: `0.7.34` / build `54`; appcast and GitHub release use
  this identity.

## Released in 0.7.34: empty-toggle transcription guard

- Dictation clips now require sustained frame-level speech activity in addition to duration and aggregate RMS, regardless of total clip length. This blocks empty record-button toggles whose handling noise has deceptively high average RMS while preserving clips with sustained voice activity.
- Regression coverage includes the observed `0.742625s` / RMS `590` empty-toggle case and a voiced short-clip allow case.
- The release includes the frame-level speech-activity gate from build `53`.

## Historical snapshot: 0.7.34

- Project root: `/Users/andy/Dev/vox` on Mac mini `AKsMini`.
- Release: `0.7.34` build `54` is the current published release. It includes
  silent-dictation suppression, numeric normalization for measurements and
  option labels, and the deployment-identity safeguards.
- Branch: `main`.

## Unreleased: compact status menu

- The menu-bar dropdown now contains exactly Dashboard, Meeting, Paste Last
  Transcription, Settings, Check for Updates, and Help.
- The version header, Dictionary shortcut, Remote Control Mode toggle, Ignore
  Record Hotkey toggle, separators, and Quit command were removed from the
  dropdown. Dictionary remains under Personalization; the two persisted remote
  compatibility preferences and their underlying behavior remain unchanged.
- `swift test`: 413 tests, 0 failures.
- `./scripts/build-app.sh`: release build, signing, and installation succeeded;
  known pre-existing Swift 6 Sendable warnings remain.

## Released in 0.7.32: dictation correctness

- Empty or silent dictation holds suppress known invented filler instead of
  pasting it.
- Letter-separated number output such as `F-I-F-T-Y feet` becomes `50 feet`.
- Option labels such as `option one` become `option 1`; ordinary small-number
  prose remains unchanged.
- The transcription prompt and postprocessor both require numeric formatting
  in quantitative contexts.
- The production bundle is `0.7.32` build `51`; the public appcast and GitHub
  release use the same identity.

## Previously released in 0.7.30: prose number contexts

- `NumberNormalizer` now converts small spelled-out numbers in quantitative
  contexts instead of leaving 1–9 as words:
  - currency: `five dollars` → `$5`, `fifty cents` → `50¢`
  - time: `three hours` → `3 hours`, `five o'clock` → `5 o'clock`
  - data sizes: `one terabyte` → `1 TB`
  - percent: `five percent` → `5%`
- Ordinary prose still keeps small counts as words (`three apples`).
- Whisper prose prompt tightened to prefer digits/symbols for these cases.
- `swift test`: 412 tests, 0 failures.

## Historical verification: August 2026

- Pre-release local app refreshed 2026-08-03: `./scripts/build-app.sh` →
  `/Applications/Vox.app`, LaunchAgent restarted
  (`com.andykumeda.vox`). Still reports Info.plist `0.7.29` / build `48`
  (version not bumped; binary includes unreleased changes).
- Live smoke confirmed: prose currency / time / measurement number forms.
- Release verification: silent-dictation filler suppression includes “The cat
  is on the mat.”; prose normalization converts letter-spelled number words and
  option labels (`option one` → `option 1`) to digits. Targeted tests and the
  dictation regression gate pass; live empty-hold and spoken-number smoke remain
  useful follow-up validation.
- Release artifact validation on 2026-08-09: `dist/Vox.app` passed strict deep
  code-signature verification; `dist/Vox.dmg` passed `hdiutil verify`; Sparkle
  EdDSA signature and appcast enclosure length were generated on `AKsMini`.

## CPU investigation (2026-08-08)

- The linked live investigation found `WindowServer` at ~140–148% CPU and
  Control Center at ~12–23%; Vox itself was ~7% before the fix and 0% after
  settling. The load persisted with Vox stopped, so Vox was not the sustained
  system-wide CPU consumer.
- The affected install had `autoShowMeetingPanel = 1`. Vox's sample showed
  the opt-in `MeetingDetector` repeatedly calling
  `CGWindowListCopyWindowInfo` / `SLWindowListCopyWindowInfo` while the user
  was in unrelated apps. The detector now skips that WindowServer query unless
  a supported meeting app/browser is frontmost, while continuing to inspect
  windows after a meeting has been detected.
- Installed and restarted `/Applications/Vox.app` with this fix. Full
  `swift test`: 409 tests, 0 failures. WindowServer remained high after Vox
  was stopped and after Control Center was restarted; this remaining issue is
  an OS/display compositor problem and may require logging out/rebooting,
  disconnecting the Brio/external display, or disabling display/video effects.

## Signing notes

- Sparkle EdDSA private key and `vox-dev` codesign identity live on `AKsMini`.
- Prefer Git push/pull between clones; do not put a live tree in iCloud Drive.
- The `0.7.32` / build `51` DMG is signed and published in the appcast. Future
  production deployments must use a new unique bundle identity before install.
