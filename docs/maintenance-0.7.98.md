# Vox 0.7.98 maintenance and usability

The starting point is 0.7.97 build 121 at `48764a9`. The owner is Codex.
The Mac changes ship together. The iPhone target is built separately.

| Work | State | Acceptance and verification |
| --- | --- | --- |
| Obsolete code and tests | Deployed | Remove unused helpers and the test-only retention bypass. Exercise the real retention and migration paths with temporary fixtures. |
| Meetings | Deployed | Display consistent timing, attribution and selection. Check the HUD, transcript formatter and session tests. |
| Mac settings and history | Deployed | Show current shortcuts, truthful retention and provider guidance, and safe destructive actions. Check settings tests and rendered views. |
| iPhone | Verified | Eliminate the disconnected test request. Check keyboard states, exchange tests and the generic iOS build. |
| Delivery | Deployed | Run the integrated suite and dictation regression, verify the signed app, DMG and published feed. |

The audit excludes generated outputs, unrelated worktrees, user files and
credentials. Historical release records, input migrations, deliberately deferred
designs, platform callbacks and active fault-injection tests remain in place.

## Cleanup verification

All 630 baseline tests passed with SwiftPM's native build system. Retention,
transcript storage, writing style and launch cleanup passed 41 focused tests.
Hotkey matching and number normalization passed 40. The comprehensive expiry
fixture now verifies transcript preservation through the normal retention
policy. This subsumes the shorter purge test. The prose number test already
covers the identical small-number example. Launch cleanup checks regular WAVs
only, including a directory named like a recording in the fixture.

## iPhone verification

Removed the host-only test recording that could leave text with no matching
keyboard. Setup now explains the working path and confirms reset. Reset checks
the request ID inside the coordinated write. Keyboard controls report missing
access, unavailable state and requests they cannot stop. Typing keys use their
actions directly, leaving accessibility hints available for spoken guidance.
All 12 focused exchange and history tests passed, including a stale confirmation
and recovered ready text. Both iOS targets built for generic iOS without code
signing. The physical Notes, permission, cancellation and Intent checks in
[Mobile](../Mobile/README.md) remain open. There is no iOS deployment.

## Meetings verification

The panel uses one locked session snapshot per tick. Stop selects the session
it just stopped. The browser, export and summary now share source labels, and
the summary prompt no longer assigns a microphone to an individual. Copy and
export require usable text and allow partial results. Delete defaults to Cancel.
File actions surface errors. A narrow window moves the toolbar below its title.

All 121 focused meeting and routing tests passed. Cases include a private
pasteboard, deletion and reselection, a timer frozen at stop and a mocked
summary request. A 640 by 380 point AppKit rendering with a long synthetic
title exposed an ellipsized Copy action. The corrected rendering showed the
full title and actions, high-contrast speaker names and an hour timestamp.
Live capture, provider responses and external export destinations remain untested.

## Mac settings and history verification

Home follows the configured recording shortcut, displays full dictations and
opens a recent meeting directly. Settings shows conflicts, keeps disabled keys
visible, and confirms before clearing history, resetting totals or removing
a key. The shared key field reports deletion failures. The settings text and
Help explain immediate retention changes and separate configuration saves.
The meeting hotkey defaults to Shift-Command-M. Existing bindings are preserved.

All 68 focused settings, history, hotkey, menu and routing tests passed.
Synthetic AppKit renders in light and dark appearance covered an empty key
field, retention and a conflict between Record and Meeting. The suite uses
temporary files for clear-success and malformed-history checks. No live
credentials or history were cleared. A scoped test lock and a value capture
for delayed suffix keys removed the baseline Swift concurrency diagnostics.

## Larger recommendations

1. Group Settings by task and add search. Keep the active providers and any
   environment overrides visible beside their controls. Test finding a shortcut
   and changing a provider without scrolling through advanced service fields.
2. Add search and date filters for dictations and meetings. Home currently
   shows only the latest 20 dictations and ten meetings. Keep search local and
   verify that deleted history disappears from results.
3. Validate handoff, permissions and return-to-keyboard prompts on an iPhone
   before expanding mobile onboarding. Include VoiceOver and a denied Full
   Access case as well as normal Notes insertion.

## Integration

All 636 tests passed with SwiftPM's native build system, up from 630 after
two duplicate removals and eight additional cases. The dictation regression
script passed all seven fixtures with quality 1.0 and zero failures. The
temporary native-build wrapper keeps the local Xcode 27 Sparkle loader
workaround outside the repository. No CI gates or dependencies changed.

## Mac deployment on 2026-12-12

The release build and the standard DMG script installed Vox 0.7.98 build 122
on AKsMini. The production LaunchAgent restarted (PID 48985). Startup reported
microphone permission, hotkey initialization and Accessibility trust. The
installed app passed deep strict signature verification, kept the previous
designated requirement and matched the staged executable, Help and service
defaults. The read-only mounted image passed checksum and code signature
checks. Its executable matched the installation. The bundled public key
verified the Sparkle signature of the 2,908,941-byte DMG.

- DMG SHA-256 `a6d80fe52df53847d360a65c33a921d3699fd24f32930724882997306aa14880`
- Executable SHA-256 `f94f8963980dd6a708f0737c2141cb93479f5e8f6c4f8d73b73fb419653a503d`
- [Release and DMG](https://github.com/andykumeda/vox/releases/tag/v0.7.98)
  and [Sparkle feed](https://andykumeda.github.io/vox/appcast.xml). For public
  acceptance compare tag and main, download and verify the DMG, then compare
  the feed version, build, URL, signature and length with the signed artifact.
- [Tag and main verification runs](https://github.com/andykumeda/vox/actions).
  The release gate runs the suite on a hosted Mac. The main branch runs
  focused history and pipeline checks. Both run the dictation fixtures.

Physical shortcut and insertion tests, live meeting capture, permission
re-grants and Sparkle client installation remain manual. The MacBook was last
verified on 0.7.97 build 121.

## Documentation follow-up on 2026-12-12

The 0.7.98 GitHub release, public DMG, Sparkle feed, Pages deployment,
[release gate](https://github.com/andykumeda/vox/actions/runs/49034366473)
and [dictation run](https://github.com/andykumeda/vox/actions/runs/49034378772)
were verified at `ca3b0f7`. The design check then flagged the existing blue
links on the documentation page.

**Deployed on AKsMini** — [0.7.99 build 123](https://github.com/andykumeda/vox/releases/tag/v0.7.99)
carries the documentation correction. WebKit measured all five underlined
16px links in both Mac appearances. Changing `#0a84ff` to `#0066cc` raised
contrast on white from 3.65:1 to 5.57:1. The design check passed without
an exception. No app code changed. All 636 tests and seven fixtures passed
again with the native builder. The read-only mounted executable matched the
installation. Strict code signing, the previous designated requirement, DMG
checksum and bundled-key Ed25519 verification passed. The restarted process
(PID 85655) reported mic permission, hotkey startup and Accessibility trust.
The manual checks above still apply.

- DMG length 2,908,848 bytes
- SHA-256 `2d3d4d82b3591a7ac792a3c57d37570ead5d2bcf920e491b1735c11b39d46f61`
- Verify [the page](https://andykumeda.github.io/vox/) and
  [feed](https://andykumeda.github.io/vox/appcast.xml) against the tagged
  files and compare the published DMG with the signed image.
