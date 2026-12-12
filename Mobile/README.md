# Vox for iPhone MVP

This experimental iOS 18+ project contains a host app and custom keyboard
extension. The scope is personal / TestFlight use with a bring-your-own OpenAI
or OpenRouter key. Accounts, sync, billing, meetings, and Android are outside this MVP.

The host app owns microphone capture, provider access, cleanup, dictionary, and
history. The keyboard provides basic QWERTY input and exchanges request state
and completed text through the App Group container. The exact Apple Notes
initiation → record → stop → one-time insertion flow remains unverified on a
physical iPhone; a successful build does not satisfy that gate.

## Build and install

1. Open `Mobile/VoxMobile.xcodeproj` from the repository root in Xcode 27.
   The current App Intent source uses iOS 27 SDK declarations, even though the
   runtime deployment target is iOS 18.
2. Select an Apple Development team for both targets.
3. Confirm these identifiers exist for that team:
   - `com.andykumeda.vox.ios`
   - `com.andykumeda.vox.ios.keyboard`
   - App Group `group.com.andykumeda.vox`
4. Run the `VoxMobile` scheme on an iPhone running iOS 18 or later.
5. Open Vox once, select a provider, enter its API key, and grant microphone access.
6. In iPhone Settings → General → Keyboard → Keyboards, add **Vox Keyboard**
   and enable **Allow Full Access** for dictation handoff.

For a compile check from the repository root, without device signing:

```sh
xcodebuild -project Mobile/VoxMobile.xcodeproj -scheme VoxMobile \
  -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build
```

The project consumes `Sources/VoxCore` as a local Swift package. Root-level
`swift test` covers the portable pipeline and exchange state machine; it does
not run the iPhone app or keyboard.

## Keyboard handoff to validate

1. In an editable Notes field, select Vox Keyboard and tap its microphone.
2. The keyboard requests `vox://dictate?id=…`. If iOS does not open Vox,
   manually open it; the host resumes the pending request.
3. After Vox starts recording, return to Notes, speak, and tap **Stop** in
   Vox Keyboard.
4. The host transcribes in the background. The visible keyboard consumes only
   the matching ready request and inserts its text once.

Start from the keyboard in the field where text should appear. Setup shows
progress and offers Stop and transcribe or Cancel during recording. If a
handoff gets stuck, Reset dictation asks for confirmation before discarding
pending text. It preserves saved history and newer requests. Without Full
Access or readable shared state the keyboard still types and disables its mic.

The host uses the configured dictation model and prose mode. Its Smart Cleanup toggle is
on by default; custom dictionary entries and encrypted raw/final history are
managed in the host app. No macOS credentials or preferences are synced.

The keyboard rejects results more than two minutes after the request was
created, including recording and processing time. This is not a two-minute
window beginning when transcription finishes. Expiry is checked when a visible
keyboard handles a ready result; it is not a background file-deletion timer.

Custom keyboards cannot capture microphone audio themselves. Secure fields
can replace third-party keyboards, and some apps disable them entirely. Full
Access enables the App Group handoff; the keyboard does not receive provider
credentials or perform transcription requests.

## Experimental App Intent

`VoxRecordingIntent.swift` also exposes **Toggle Vox Dictation** through App
Intents/Shortcuts with a Live Activity. This is a separate feasibility path,
not a verified replacement for the keyboard handoff. It shares the host
recorder and cancellation path, but skips cleanup, dictionary entries and
host history. A background Intent leaves pending keyboard handoffs alone.
Opening Vox in the foreground or following the keyboard link can resume a
handoff. Stopping through the Intent reports the outcome of that request,
even if another recording starts immediately. Its initiation and stop behavior must be
proven on the physical device before treating it as usable from Notes.

## Local data

The App Group is `group.com.andykumeda.vox`:

- `dictation-exchange.json` stores request state and the pending result as
  ordinary JSON. Consuming, cancelling, or replacing the request clears that
  result; transcript-history encryption does not cover this handoff file.
- `History/history.json` contains an encrypted transcript envelope despite its
  filename. The encryption key and provider keys live in the host's Keychain.
  Unreadable history blocks saving and deletion. Reload saved history after
  restoring access. Missed entries are not automatically retried.
- `Dictionary/dictionary.json` stores plain-text dictionary entries.
- `Recordings/` holds temporary WAVs, removed after processing or cancellation.

## Cancellation and provider data

The host checks for keyboard cancellation while it is running. Cancellation
stops capture, cancels outstanding processing, and blocks history writes if
it wins before the request becomes ready. A suspended host cannot poll until
it resumes. Immediately before sending Smart Cleanup text, Vox checks that
the same request is still transcribing. Cancelling cannot recall audio or
text already sent to a provider.

If the host loses access to keyboard state, it stops recording or processing
and retries while running. Once access returns, it marks the interrupted
request failed so you can retry. A newer request or completed result is
preserved.

The selected dictation provider receives audio. Smart Cleanup sends processed
text (including any applied dictionary replacements) to the configured cleanup
provider. The mobile host does not append the dictionary as a separate prompt.
Local encryption does not change provider retention.

## Required physical-device checks

Start with the shortest decisive Notes test on an unlocked iPhone: invoke the
chosen trigger, speak a known sentence, stop, and verify that exact text appears
once in the original field. Record the device, iOS version, trigger, and result
in `HANDOFF.md` before expanding the MVP.

Cancel while permission is pending, during capture and during transcription.
Check that the microphone indicator goes off, no late result or new history
entry appears, and a fresh request works. Try the Intent during a host request
and confirm it does not replace it. Then verify expired/stale
requests, keyboard dismissal/reopening, switching fields, loss of network,
background-task expiration, Full Access disabled, and a secure field. Confirm
that each failure preserves existing text and does not insert an older result.
Build success, a state-machine unit test, or installation alone cannot replace
these checks.


For PR 10, leave a keyboard handoff pending and launch the Intent with the
host closed. Confirm no microphone activation until explicitly opening Vox.
Cancel just as transcription finishes and check that no new cleanup request
starts after the host sees the cancellation. Interrupt shared storage access
during recording and restore it, then check that a fresh request succeeds.
Cancel an Intent during transcription and immediately begin another recording.
Verify the first reply reports cancellation and the second recording continues.
