# Microphone fallback and Sparkle release — 2026-09-30

| Workstream | Owner | Acceptance | State |
| --- | --- | --- | --- |
| Built-in fallback | Codex | Missing preferred input uses only built-in input; preference retained; reconnect restores preferred; menu and tooltip show fallback | In progress |
| Release 0.7.68 / 92 | Codex | Tests/regression pass; unique signed bundle and DMG; Sparkle signed appcast published; MacBook updated | In progress |

Fallback changes AudioInputDevice, AudioRecorder, PinnedAudioInputMonitor, MenuBarController and SettingsWindow; focused route and recorder tests cover disconnect/reconnect and no eligible fallback. Release depends on fallback verification. Manual MacBook dictation and Sparkle integration must pass before commit/publication. No Bluetooth or virtual-device fallback; System Default retains its behavior.

## Verification and deployment

- 470 macOS and 13 VoxCore tests pass; seven dictation fixtures report quality 1.0 and failure rate 0.0.
- 0.7.67 / build 91 installed on mini and MacBook; strict codesign passes with the same designated requirement as previous installs. DMG verification and Sparkle signing pass (2,669,550 bytes).
- MacBook startup confirms built-in fallback while retaining absent BOYA as preferred; microphone permission, hotkey startup and Accessibility trust pass.
- Awaiting user Fn dictation/menu notice/reconnect smoke before release commit. Public release and live appcast verification pending.

## Follow-up: unplug-only test

- User confirms no Teams or other audio application was used; test is only removing external BOYA.
- Build 91 logs show fallback at 15:43:14Z and capture bound to BuiltInMicrophoneDevice. Later fallback dictations got HTTP 200 and completed paste; some earlier clips were rejected as silence. Core Audio reads built-in input level 0.75.
- Settings cached device list until manual Refresh. Build 92 subscribes to route reconciliation notifications, refreshes automatically and distinguishes Preferred input from Active input.
- Full tests pass: 471 macOS + 13 VoxCore. Build 92 deployment and live Settings validation in progress.

- Build 92 is installed on both Macs; strict codesign and DMG verification pass. Signed Sparkle candidate is 2,672,679 bytes. Awaiting open-Settings unplug/reconnect and dictation confirmation; appcast entry is prepared but unpublished.

## Release superseded by 0.7.70 — 2026-10-08

The user requested publication before the remaining live smoke so the second Mac can update and test. Fallback code/tests are included in source commit 4720455, released as 0.7.70 / 94. The pending 0.7.68 appcast entry was superseded by 0.7.70 in commit 7b2262e. Current test evidence is 478 macOS + 13 VoxCore tests and seven dictation fixtures passing. GitHub release, public DMG, and live Sparkle feed 0.7.70 / 94 are verified. Remaining live Settings unplug/reconnect and second-Mac Sparkle/dictation checks are unverified. State: Deployed to local production, GitHub, and the live Sparkle feed; second-Mac update remains unverified.

GitHub Release Gate, source/final-main dictation regression, and Pages deployment all passed. HEAD and origin/main match 7b2262e.

## USB reconnect recovery — 0.7.72 / 96 (2026-10-10)

| Workstream | Owner | Acceptance | State |
| --- | --- | --- | --- |
| USB UID recovery | Codex | Exact UID first; recognize one USB manufacturer/model/interface match after a location change; ambiguous matches keep built-in fallback; Settings agrees with capture | Verified |
| Production/Sparkle | Codex | Unique signed identity installed on both Macs; DMG signed and published; live feed and CI verified | Deployed |
| Physical MacBook smoke | User | BOYA unplug/reconnect across ports with Settings open, then spoken Fn dictation | Not started |

MacBook logs show BOYA UID location changed from `100000` to `1100000`; exact-only resolution was the cause of the persistent disconnected selection. Changed modules: AudioInputDevice and SettingsWindow; the monitor and recorder both consume shared device resolution. Seven new regressions pass; full tests: 487 macOS + 13 VoxCore; seven dictation fixtures pass (quality 1.0, failure rate 0.0). Strict signatures, previous designated requirement, microphone permission, hotkey and Accessibility startup pass on both installed Macs. Source `6d356ed` and appcast `ec3d015` are pushed; GitHub release v0.7.72 is published. User explicitly requested publication before checking physical reconnect later. The separate MacBook source checkout is untouched. HANDOFF.md records package hash and runtime process evidence.

Final publication verification: raw/live feed advertise 0.7.72 / 96 with the correct URL, signature and 2,694,396-byte length. Anonymous public DMG SHA-256 matches the package; Sparkle Ed25519 verification against the bundled public key passes. GitHub Pages, Release Gate, and source/final-main Dictation Regression checks passed. HEAD and origin/main match ec3d015. Physical reconnect and spoken smoke remain unverified.
