# Vox 0.7.98 maintenance and usability

The starting point is 0.7.97 build 121 at `48764a9`. The owner is Codex.
The Mac changes ship together. The iPhone target is built separately.

| Work | State | Acceptance and verification |
| --- | --- | --- |
| Obsolete code and tests | Verified | Remove unused helpers and the test-only retention bypass. Exercise the real retention and migration paths with temporary fixtures. |
| Meetings | Not started | Display consistent timing, attribution and selection. Check the HUD, transcript formatter and session tests. |
| Mac settings and history | Not started | Show current shortcuts, truthful retention and provider guidance, and safe destructive actions. Check settings tests and rendered views. |
| iPhone | In progress | Eliminate the disconnected test request. Check keyboard states, exchange tests and the generic iOS build. |
| Delivery | Not started | Run the integrated suite and dictation regression, verify the signed app, DMG and published feed. |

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
