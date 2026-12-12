# PR 10 iPhone review fixes

All four changes share MobileDictationCoordinator and the exchange contract.
Owner is Codex. Production release preparation is in progress. No physical iPhone checks yet.

| Work | Status | Acceptance and verification |
| --- | --- | --- |
| Handoff | Verified | Cold Intent leaves pending handoff alone. Check foreground entry points and build host. |
| Cleanup | Verified | No cleanup send after observed cancellation. Test cancellation before the next poll. |
| Recovery | Verified | Failed poll stops capture. Retry failure for that ID only. Test loss, recovery and replacement. |
| Intent reply | Verified | Stop returns its own task outcome. Check immediate replacement and build host. |

## Local verification

630 tests passed with `swift test --build-system native`, including three new
MobileDictationExchangeTests for the pre-send check, storage recovery and
preserving terminal results. The unsigned iOS 27 generic-device build passed
for VoxMobile and VoxKeyboard. An existing Swift 6 isolation warning remains
in MobileSettings.swift. A temporary macOS harness used the coordinator with
mock recorder, transcription, background task and activity dependencies.
It passed cold Intent rejection, foreground resume, failed poll recovery and
cancellation with immediate replacement. No provider requests or live capture
were used. See [device checks](../Mobile/README.md).
