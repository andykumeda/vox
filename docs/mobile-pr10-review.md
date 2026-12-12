# PR 10 iPhone review fixes

All four changes share MobileDictationCoordinator and the exchange contract.
Owner is Codex. The Mac app is deployed on AKsMini and the MacBook. The mobile changes are source only. No physical iPhone checks yet.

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

## Mac release 0.7.97 / 121

[PR 10](https://github.com/andykumeda/vox/pull/10) includes fixes at
`d27d4b3`. The default local SwiftPM regression invocation built but its
test helper could not load Sparkle. A temporary SwiftPM native build system
wrapper ran the same regression script successfully (7 fixtures, quality
1.0, zero failures), build-app.sh and make-dmg.sh. The second signing pass
produced a different signature, so the exact app saved from packaging was
installed before restarting the LaunchAgent. Strict codesign, unchanged
designated requirement, disk image checksum, bundled-key Ed25519 verification
and installed versus mounted executable equality passed. PID 14535 reported
mic permission, hotkey startup and Accessibility trust.

- DMG 2,882,386 bytes, SHA-256
  `0756408af108f101d7c32c80e4501afd27c2498e79a1c8e6cf6d9458b404c5e0`.
- Executable SHA-256
  `0050add3a67bdca73323ee671a2cd4d1b05c39cc453cfb30423dbca45bbe4a7e`.
- MacBook deployment on 2026-12-12 used the public 0.7.97 DMG directly.
  Vox 0.7.96 was stopped. The DMG and executable matched the hashes above.
  The live feed signature verified against the installed public key. Strict
  code signing passed and the designated requirement was unchanged. Loaded
  the existing LaunchAgent and confirmed one running process (PID 14593),
  microphone permission, hotkey startup and Accessibility trust. The old
  bundle was moved to Trash. No physical Fn dictation was attempted.
- Live Mac retention, paste and second-Mac Sparkle install remain unverified.
  The DMG does not install the iPhone app.
