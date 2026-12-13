# Vox

Push-to-talk voice dictation for macOS (Apple Silicon). Hold **Fn**, speak, release — Vox transcribes via OpenAI or OpenRouter and pastes at the cursor in whichever app has focus. Also includes an AI chat window you can talk to, a meeting-transcription mode (system audio + your mic in parallel), a personal dictionary, and an opt-in LLM cleanup pass.

For end-user instructions, read [Quick Help](Resources/help.md). For current deployment status, verified behavior, and outstanding manual checks, read [HANDOFF.md](HANDOFF.md) before changing the project. See the [maintenance review](docs/maintenance-0.7.98.md) for current cleanup and usability checks and the [September audit](docs/codebase-audit.md) for earlier findings.

Default transcription model is `gpt-4o-transcribe` for better dictation accuracy. The model presets and custom service fields are configurable in Settings.

## Service configuration

Settings provides API/service configuration for provider endpoints, models, request budgets, service options, and estimated audio prices. Smart Cleanup, meeting summaries and AI chat default to **Follow dictation provider**; each can be explicitly set to OpenAI or OpenRouter independently. Selecting OpenRouter for dictation therefore routes these text requests through OpenRouter unless you deliberately override them. Missing credentials or failed requests never trigger a hidden switch to another provider.

Configuration precedence is **environment override → saved Settings value → bundled default**. Defaults live in `Sources/VoxCore/Configuration/service-defaults.json`. Each camelCase configuration key has an environment override named `VOX_` plus the key converted to uppercase snake case (for example, `cleanupTimeout` becomes `VOX_CLEANUP_TIMEOUT`). Environment variables must be present in the Vox process environment; exporting one in a terminal does not change an already running LaunchAgent. API keys remain in Keychain.

Meeting speech transcription remains an explicit choice between Deepgram, OpenAI Whisper, and OpenRouter because the clients require their respective diarization and timestamp response formats. Choosing OpenRouter for dictation does not switch meeting audio transcription. Price fields are estimates rather than provider billing records; cleanup, summary and AI chat charges are excluded from dictation totals. See [the service configuration ledger](docs/service-configuration-status.md) for verification and deployment status.

## iPhone MVP

The repository also contains an experimental iOS 18+ host app and custom
keyboard extension. It reuses Vox's transcription, silence gate, cleanup,
dictionary, and post-processing core. The host app owns microphone capture;
the keyboard requests a handoff and receives completed text through an App Group. Opening the host may require a
manual app switch. The exact Notes initiation, recording, and one-time insertion
flow remains an unverified physical-device gate. This is a focused personal /
TestFlight MVP with a bring-your-own OpenAI or OpenRouter key. See
[Mobile/README.md](Mobile/README.md) for signing, installation, and physical
iPhone validation steps.

If text appears slowly after you release Fn, check `~/Library/Logs/vox.log`.
Vox logs `transcription http attempt` and `dictation timing` lines so you can
tell whether the wait is the transcription request, Smart Cleanup, or
paste insertion. Long dictations get a larger transcription timeout budget than
short clips; the attempt log includes both the request timeout and the remaining
hard deadline shared by all retry attempts. Holding Option while pressing Fn
skips Smart Cleanup for that recording. Routine transcript diagnostics record character and word counts rather than
transcript bodies. Provider and system failures are also recorded as errors.

## Modes

Vox runs in one of two text-shaping modes:

- **Prose** — capitalizes sentence starts, ensures a space after `.`, `!`, `?`, detects questions, and synthesizes a Space keystroke for inter-sentence separation. Spelled-out quantities become digits in quantitative contexts (`five dollars` → `$5`, `three hours` → `3 hours`, `one terabyte` → `1 TB`, `option one` → `option 1`), small-number ranges (`around four or five` → `around 4 or 5`), and bare times at a clause end (`meet at four` → `meet at 4`); letter-spelled numbers such as `F-I-F-T-Y feet` are also normalized (`50 feet`). Standalone quantities of at least five digits receive comma grouping (`300000` → `300,000`). Ordinary small counts stay words (`three apples`). Spoken digit sequences stay separate (`testing one two three` → `Testing 1 2 3.`), while compound quantities such as `twenty three` still become `23`. Empty toggles are rejected before transcription when no sustained speech activity is detected; scattered clicks cannot accumulate into a speech run. Number phrases too large to convert safely stay as words, and sentence capitalization supports Unicode letters whose uppercase form expands to multiple characters.
- **Command** — no auto-capitalize, no trailing period, aggressive number-to-digit conversion, spoken-punctuation expansion (`dash`, `dot`, `pipe`), NATO phonetic letters after dashes, and trailing-keyword key-event synthesis (`tab`, `return`, `escape`, `control X`).

Mode is auto-selected by the frontmost app: terminals (`Terminal.app`, `iTerm2`, `Warp`, `Ghostty`, `Alacritty`, `kitty`, `WezTerm`, `Hyper`, `Wave`, `Tabby`) → command; everything else → prose. Settings → Mode can instead use **Always prose** or **AI chat**. The **mode-toggle hotkey** (default `⌃⌥M`) turns AI chat on; pressing it again returns to the mode you were using.

### AI chat

In **AI chat** mode, dictation opens in a small chat window instead of being pasted. Edit the text if you like, then press **Return** to send it. The reply streams into the window, and you can continue by speaking or typing.

- **Return** sends, **Shift-Return** adds a line and **Escape** closes the window. While a reply arrives, the send button stops it and keeps the text received so far. After a failed request, **Try Again** sends the same conversation again.
- The window takes the keyboard without activating Vox, so closing it returns you to the app you were using. While it has the keyboard, dictation goes to its message field in every mode.
- Speech is formatted as prose. With Smart Cleanup on, spoken edits such as `scratch that` still apply. The cleanup model pass is skipped, because you can edit the text before sending it.
- The conversation stays in memory. Closing the window keeps it; **New chat** or quitting Vox clears it. Your dictated words are also saved in dictation history, labeled `chat`.
- Each time you press Return, Vox sends the whole conversation to the provider under Settings → Text providers → **AI chat**. The bottom of the window shows the model and provider. Under **API and service configuration**, `openaiChatModel` and `openrouterChatModel` set the model (default `gpt-4o-mini` for both), `chatSystemPrompt` sets its instructions, `chatMaxTokens` limits each reply and `chatTimeout` sets the request timeout in seconds. The `temperature` setting does not apply to chat.

## Requirements

- macOS 13+ on Apple Silicon.
- Full Xcode 16+ selected with `xcode-select`. The standalone Command Line
  Tools package is not sufficient because it omits the SwiftUI macro plugin.
- An [OpenAI API key](https://platform.openai.com/api-keys) or an [OpenRouter API key](https://openrouter.ai/keys) for dictation.
- `git` (preinstalled on macOS).
- *Watch out:* if Homebrew OpenSSL 3 is on `PATH` ahead of `/usr/bin/openssl`, `create-dev-cert.sh` may fail with `MAC verification failed` during the PKCS#12 import. The script pins `/usr/bin/openssl` internally; if you still see it, run `which openssl`.

## Quick start

End-to-end from a fresh Mac:

```sh
# Install Xcode from the App Store, launch it once, then select it:
sudo xcode-select -s /Applications/Xcode.app/Contents/Developer
git clone https://github.com/andykumeda/vox.git
cd vox
./scripts/setup.sh
```

`setup.sh` is idempotent. It verifies a complete Xcode toolchain (including
SwiftUI macros), Swift, `/usr/bin/openssl`, the `security` CLI, and architecture;
uses an installed Apple team signing identity when available, otherwise
creates the `vox-dev` self-signed fallback if missing (prompts for **login
keychain password**); builds, installs, launches, and prints the permission
checklist.

Then:

1. Grant **Microphone**, **Input Monitoring**, **Accessibility** when macOS prompts (or in System Settings → Privacy & Security if a prompt was missed). Meeting transcription also needs **Screen Recording**.
2. Click the menu-bar Vox icon → **Settings**. For direct OpenAI, paste your OpenAI API key → **Save API keys**. For OpenRouter, select **Dictation provider → OpenRouter**, paste the key → **Save API keys**. Click **Always Allow** on the keychain prompt.
3. Hold **Fn**, speak, release.

## Developing on two Macs

Keep an independent local clone on each Mac rather than placing a live Git
working tree in iCloud Drive. SwiftPM's `.build` tree, Git metadata, symlinks,
and code-signing artifacts should stay on a local filesystem. Use Git to hand
work between machines, and edit a branch on only one Mac at a time:

```sh
# Before switching Macs
git status
swift test
git push

# On the other Mac
git fetch origin
git switch <branch>
git pull --ff-only
```

Document and commit every completed change. Record pending live smoke for paste,
remote insertion, TCC, meeting capture, and Sparkle accurately; pending smoke
does not waive the commit requirement. Every push must include the matching
Sparkle DMG, GitHub release, and verified public appcast. Avoid switching Macs
mid-change for those surfaces; never synchronize `.git`, `.build`, `dist`,
logs, or credentials through a cloud drive.

Run `./scripts/setup.sh` once on each Mac to select its signing identity and
establish its TCC grants. Prefer an Apple-issued team identity and keep the
installed app's signing requirement stable across rebuilds. Do not alternate
differently signed development bundles on one Mac. Official DMGs and Sparkle
signatures are produced only on the Mac mini
(`AKsMini`), where the Sparkle EdDSA key is installed.

Codex Desktop may run on one Mac while its project workspace executes on the
other. Confirm the execution host with `hostname` before building, installing,
or interpreting paths: commands affect the workspace host, not necessarily the
Mac displaying the Codex window.

## Updating

Vox ships in-app updates via **Sparkle**. Click the menu-bar icon → **Check for
Updates…**, or wait for the daily auto-check. Releases are not notarized;
current builds prefer an Apple-issued team identity, with self-signed and
ad-hoc development fallbacks. An update can require re-granting Microphone,
Input Monitoring, Accessibility, and Screen Recording. See
[docs/UPDATING.md](docs/UPDATING.md) for the manual fallback.

## Manual build

```sh
./scripts/create-dev-cert.sh   # fallback only when no Apple team identity exists
./scripts/build-app.sh
launchctl kickstart -k "gui/$(id -u)/com.andykumeda.vox"
# Before the LaunchAgent exists, use: open /Applications/Vox.app
```

`build-app.sh` prefers an installed Developer ID Application or Apple Development identity. Its stable Apple team identifier allows macOS Keychain authorization to persist across rebuilds. If neither exists, the script falls back to the self-signed `vox-dev` identity created by `create-dev-cert.sh`, then to ad-hoc signing. No signing mode guarantees TCC persistence. With the self-signed fallback, modern macOS may still ask for Keychain authorization after each changed build because it records a per-build code hash rather than a team identifier.

By default the script installs the signed build to `/Applications/Vox.app`; set `INSTALL_TO_APPLICATIONS=0` to only write `dist/Vox.app`.

Every installed production build must be distinguishable from the last public
release. Before running this deployment path, check the newest identity in
`docs/appcast.xml`, `Resources/Info.plist`, and the installed bundle; bump both
`CFBundleShortVersionString` and `CFBundleVersion` to a new, unique identity.
Never install changed code under a version/build already used by a public or
unreleased deployment.
For an unreleased local deployment, record the new identity in `HANDOFF.md`
but do not edit the Sparkle appcast or publish a DMG unless cutting a public
release.

On first app launch, Vox installs a per-user LaunchAgent at
`~/Library/LaunchAgents/com.andykumeda.vox.plist` and hands off to that
supervised process. If Vox crashes or exits abnormally later, launchd restarts
it automatically. **Quit Vox** exits normally and stays stopped. After replacing
an already-running bundle, restart the LaunchAgent so the process loads the new
executable; merely opening an installed app can leave the older process alive.

For an ordinary launch, use the app bundle rather than running the binary directly:

```sh
open /Applications/Vox.app
```

Running `./dist/Vox.app/Contents/MacOS/vox` from a shell makes the process a child of the terminal, and TCC attributes Accessibility grants to the terminal instead of Vox — paste silently fails.

## Hotkeys

Settings → Hotkeys lets you rebind:

| Hotkey | Default | Trigger | Purpose |
|---|---|---|---|
| Record dictation | `Fn` | press-and-hold | hold to record, release to transcribe + paste |
| Mode toggle | `⌃⌥M` | tap | turn AI chat on, or return to the previous mode |
| Meeting panel | `⇧⌘M` | tap | toggles the floating Meeting Record/Stop panel |
| Paste last transcription | *(disabled)* | tap | re-pastes the most recent dictation. Pick a combo to enable. |

Choose **Press-and-hold** or **Tap-to-toggle** for recording. Settings flags matching enabled shortcuts. Disabled shortcuts retain their key combinations.

Hold **Option while pressing the record hotkey** to bypass Smart Cleanup and spoken editing triggers for that recording. Normal mode formatting, dictionary substitutions, and suffix keys still apply.

## Verbatim / literal

Two ways to bypass Smart Cleanup for a single dictation:

- **Hold Option + record hotkey** — skip Smart Cleanup and editing triggers.
- **Say "verbatim" or "literal" as the first word.** The prefix is stripped and Smart Cleanup and editing triggers are skipped.

Both controls bypass the cleanup stage, not the earlier mode formatting and
dictionary stage. Capitalization, punctuation, number normalization, dictionary
substitutions, and suffix-key detection can still change the provider text.
The original speech-to-text result is retained separately in dictation history.

## Settings

Click the menu-bar Vox icon → **Settings**. While Settings is selected, the Vox window raises above normal app windows so it does not get hidden behind a larger window:

- **Dictation provider** — OpenAI (default) or OpenRouter. OpenRouter uses `openai/gpt-4o-transcribe`; switching back restores your direct OpenAI model preference. Create a key at [OpenRouter API Keys](https://openrouter.ai/keys), then save it in **OpenRouter API key**. It is stored separately in Keychain (`com.andykumeda.vox` / `openrouter-api-key`). Smart Cleanup, meeting summaries and AI chat follow the dictation provider by default, with independent explicit overrides. The OpenAI meeting transcription backend still uses the OpenAI key.
- **Save API keys** — one button saves all entered OpenAI, OpenRouter, and Deepgram keys. Blank fields preserve saved keys. **Clear…** asks before removing a provider key. Advanced configuration changes require **Save service configuration**. Restart Vox after changing `meetingChunkDuration`.
- **OpenAI API key** — stored in the macOS Keychain (`com.andykumeda.vox` / `openai-api-key`). Click **Always Allow** on the keychain prompt the first time.
- **Model** — `gpt-4o-transcribe` (default), `gpt-4o-mini-transcribe`, or `whisper-1`. Vox estimates audio cost with bundled rates of $0.006/min, $0.003/min, and $0.006/min respectively; these estimates can be overridden in API/service configuration and are not live billing quotes. Check [OpenAI pricing](https://openai.com/api/pricing/) for current charges.
- **Usage (lifetime)** — calls, audio minutes, words, USD estimate. **Reset totals…** asks for confirmation and leaves history intact. Estimate = `audioMinutes × model.usdPerMinute`; OpenRouter uses the full-model estimate, while actual token-based charges are shown in OpenRouter Activity. This estimate excludes cleanup, AI chat, meeting summaries, and any separately billed output tokens.
- **Mode** — `Auto (detect by app)` / `Always prose` / `AI chat`. Prose uses symbols for exact prices (`five dollars` → `$5`) while preserving approximate ranges in conventional words (`a few hundred dollars`, not `a few $100`).
- **Smart cleanup** — opt-in LLM cleanup using the configured provider and model adjusts punctuation and capitalization in prose while preserving every dictated word. Prose formatting joins an STT-inserted `. And …` as `, and …` and removes a leading `And` before a full sentence; cleanup rejects any new sentence-initial “And” or semicolon. If the model adds, removes, or repeats wording, Vox discards that cleanup and uses the pre-cleanup transcription, preventing lost words and preventing questions or requests from becoming assistant answers. An explicit `scratch that, …` after an unfinished phrase replaces only that phrase back to the nearest clause boundary—even when the speech pause is transcribed as a comma, dash, or ellipsis—while the established sentence context remains. Personalization → **Custom Instructions** can use the inline `cleanup-profile.md` fallback or a linked Markdown file that is read fresh and sent to the configured cleanup provider with each eligible dictation. Bypassed by verbatim modifier or "verbatim"/"literal" prefix word.
- **Meeting mode** — enable the meeting panel and Screen Recording capture. Includes a consent acknowledgement (you must inform participants before recording).
- **Recordings storage** — dictation audio stays temporary. Audio for complete saved transcripts is temporary by default; opt in to retain it for 7, 30 (default), or 90 days. Incomplete meeting audio is protected. Changes apply to existing recordings. See the meeting retention policy below.
- **Microphone** — choose **System Default** or pin Vox to a specific input device. A pinned device is selected by its persistent Core Audio UID and kept as macOS's default input while Vox runs, including across output changes and device reconnects. Vox also binds it before every dictation; if it is disconnected, Vox temporarily uses the built-in microphone and shows a notice in the menu and tooltip. Settings updates automatically and shows the active built-in microphone as “automatic” in the Input picker while the preferred microphone is unplugged. Vox restores the preferred microphone when it reconnects. If a USB microphone returns with a changed port-dependent UID, Vox recognizes a single available input with the same manufacturer, model, and audio interface. Multiple matching inputs require choosing the intended microphone again. If no built-in microphone is available, recording fails safely. If another app leaves that microphone's writable macOS input level below 70%, Vox restores it to 75% before recording. Devices without a software volume control are left untouched.
- **Dictation history** — encrypted raw STT and final delivered text, with a **Raw vs final** disclosure when the texts differ and retention choices (forever / 1y / 90d / 30d). Expiration is checked on save, launch, activation, wake, calendar day changes, and when changing the retention setting. Shortening retention may remove older entries immediately. **Clear dictations…** asks for confirmation and preserves unreadable files, meeting transcripts and usage totals. Prose transcription asks the STT provider for literal, non-interpretive speech; punctuation and formatting are handled afterward.
- **Writing-voice skill export** — Personalization → Custom Instructions exports an import-ready `SKILL.md` for Codex, Claude, or another instruction-aware app. It infers style from attributable raw dictation transcripts before cleanup, while using final text only for raw-vs-final cleanup patterns. Command-mode and AI chat dictations are left out. It does not embed transcript bodies or treat remote meeting participants as the user's voice. Users who already have a writing-voice skill can simply link it instead. About 100 prose dictations gives a rough first pass; roughly 500 dictations or 10,000–15,000 words across varied contexts is the recommended target for a relatively accurate guide.
- **Paste behavior** → **Keep transcription on clipboard after paste** — on by default. When on, transcribed text remains on your clipboard so you can paste again if focus moved away. When off, prior clipboard text is restored ~1.5s after paste; restore is skipped if anything else writes to the clipboard in the meantime. Remote insertion paths skip restoring the prior clipboard because remote clipboard synchronization can lag behind the local paste event.
- **Sounds** — choose the macOS alert used for start recording, stop recording, and errors, or None to silence a cue. Preview each sound from Settings. Vox prepares the start cue silently after launch, then plays it before the microphone opens to reduce startup delay while keeping the cue audible; Bluetooth output can still take time to wake.
- **Hotkeys** — rebind any of the four hotkeys (see table above).

## Dictation troubleshooting

- **Wrong transcription with delayed start/stop sounds** — pin the intended USB/studio mic under Settings → Microphone. Vox keeps that device as macOS's default input while it runs, including when the output switches to Bluetooth, and will not fall back to a Bluetooth input. In `~/Library/Logs/vox.log`, `AudioRecorder.start inputFormat sampleRate=8000.0` indicates a Bluetooth-route transition; Vox retries once if the hardware format changes during startup. Bluetooth output can still delay the audible cue while the speaker wakes.
- **Vox hears silence after a conferencing app** — some conferencing apps automatically adjust microphone gain and can leave the system input level very low afterward. For a pinned microphone with a writable volume control, Vox restores levels below 70% to 75% when recording starts; normal levels are preserved.
- **Text appears slowly after recording** — check `~/Library/Logs/vox.log` for `dictation timing`, `transcription request model=...`, `transcription api key read elapsed=...`, and `transcription http attempt` lines. A slow first dictation after relaunch can be Keychain warming; longer waits after that are usually the transcription request, network path, or Smart Cleanup. The `timeout=...` value scales up for longer WAVs. `resource_timeout=...` is the remaining hard deadline shared by the request and any retry, so retries cannot multiply a stalled request into a much longer wait.
- **Raw-vs-final troubleshooting** — open Dashboard → Home and expand **Raw vs final** on a recent dictation when the texts differ. Equal entries intentionally have no disclosure. This compares the initial speech-to-text result with final output, not the recording with its transcription: Vox deletes the WAV after processing. Routine transcript diagnostics contain counts and timing, not transcript bodies.

## Dictionary

Personalization → **Dictionary** lets you define custom substitutions:

- Spoken `vox` → replacement `Vox` (proper-noun fix in prose).
- Spoken `next field` → replacement `next tab` to insert "next" + Tab key.
- Mode scope: command, prose, or both.
- "Match only at start" anchors to the first word of an utterance.

Dictionary saves create their storage folder on first use, including in the iOS App Group.

12 built-in fixups are active behind the scenes (e.g. `ls -shell` → `ls -l`). To silence one: **Reveal in Finder**, edit `dictionary.json`, set `"enabled": false`. Reloads automatically.

A replacement that ends with one of these words fires that key after pasting:

- `tab` — Tab (needs at least one preceding word)
- `return`, `enter`, `newline` — Return
- `escape`, `esc` — Esc
- `control X` — Ctrl+X (any letter)

## Meeting transcription

Enable **Meeting Transcription (Beta) → Enable Meeting Mode** in Settings and acknowledge participant consent before recording. Vox transcribes meetings by capturing **system audio** (Zoom/Meet/etc, via ScreenCaptureKit) and your **local mic** in parallel.

- Drag the meeting panel by its title bar. Vox remembers its position across reopening and restarts and keeps it on an available display.
- Press the meeting hotkey (default `⇧⌘M`) to toggle the floating panel. Pick **Meeting** from the menu bar or select the **Meeting** section in the Vox window to open the Meeting view and bring the floating panel forward.
- Click the green **Record** disc to start. Click the red **Stop** square to end.
- Close or minimize the panel with the macOS window buttons while recording continues. Reopen it with the meeting hotkey or **Meeting** menu to see the timer or stop.
- On Stop, Vox transcribes via the configured provider:
  - **Deepgram Nova-3 (default if a Deepgram key is set)** — each captured source is submitted in a separate whole-meeting request and the resulting segments are aligned on the meeting timeline. The microphone is labeled `Microphone`; diarization within the system and optional Phone/FaceTime streams produces anonymous `Speaker` labels. Vox preserves separate speaker-ID ranges for those remote sources.
  - **OpenAI Whisper** — mic and system streams are chunked, transcribed independently, and tagged `Microphone` (mic) vs `Other` (system). No within-stream speaker separation.
  - **OpenRouter** — uses the saved OpenRouter key and a separately configured meeting model (`openrouterMeetingModel`, default `microsoft/mai-transcribe-2`). Mic and system audio use timestamped chunks labeled `Microphone` and `Other`. Audio is converted to mono WAV for the transcription request; unusually long chunks can exceed the upload limit. Optional provider options can enable speaker labels; identities remain scoped to each chunk and cannot be matched across chunks. Models without structured timestamps fail explicitly. Requests never switch providers after a failure.
  Provider is selectable in Settings → Meeting Transcription (Beta). OpenRouter uses the `openrouter-api-key` Keychain item; Deepgram uses `deepgram-api-key`. Under **API and service configuration**, set `openrouterMeetingModel`, optional JSON `openrouterMeetingProviderOptions`, and the estimated `openrouterMeetingUSDPerHour`. Save service configuration before starting a new meeting.
- Vox automatically retries eligible failed or incomplete meetings with preserved audio at startup, on wake, and periodically (default every hour, configurable as `meetingRecoveryInterval` in seconds under **API and service configuration**). It uses the currently configured meeting provider, sends the recording to that provider again, and may incur additional charges. The existing transcript remains available during retry; original audio stays protected until a replacement is saved. Recovery needs the original source manifest and timing recorded by this version; older meetings without that information remain protected for review. Cancelling an automatic recovery stops automatic retries for that meeting. Previously deleted audio cannot be recovered.
- Sources verified as exact digital silence do not prevent a transcript from completing. Quiet or unreadable sources still require processing; a failed recovery reports its cause and keeps the original audio.
- Audio for a complete saved transcript is temporary by default. Settings → **Recordings storage** → **Retain encrypted meeting recordings** keeps its original streams locally for **7 / 30 / 90 days**, with **30 days** selected initially. Failed, cancelled, empty or potentially incomplete meetings keep available audio encrypted until the transcript is complete or the meeting is deleted, regardless of this setting. Raw provider segments, displayed segments and summaries remain in encrypted transcript files.
- Recording expiry counts from meeting end (start time for older records without an end). Policy changes apply to existing audio; turning retention off purges eligible audio at the next check. Checks run at launch, activation, wake, day changes, after processing and during storage refresh. Active recordings/processing are protected; deleting a meeting also deletes its audio.
- Retained source audio uses authenticated block encryption with the existing Keychain history key. Capture/upload files are temporarily unencrypted. Encryption/deletion failures preserve files for retry and appear as meeting warnings and Settings storage errors. If metadata is corrupt or Keychain is unavailable, audio is preserved until access is restored. Previously purged audio cannot be recovered. Playback and audio export remain unavailable.
- Stop opens the matching meeting. Click a recent meeting on Home to reopen it. **Copy Transcript** and **Export…** are available once there is text, including partial results. Export supports plain or timestamped text.
- The transcript browser exposes a raw-provider comparison when filtering or cleanup changed the delivered meeting transcript. Manual retranscription is unavailable. Eligible meetings retry automatically as described above.
- Meeting silence handling does not guarantee that silent streams are skipped before upload. When available, the Phone/FaceTime loopback track is processed as a separate stream by the selected meeting provider.

Permissions: **Screen Recording** (system audio + window-title polling for auto-detect), **Microphone** (local stream).

The mic recorder runs a per-second peak-power watchdog so a stalled OS-level audio input (Teams renegotiating, USB power management, exclusive-access contention) self-recovers. After 30 s of consecutive floor-level silence the watchdog tears down the recorder, archives the part-file, and starts a fresh one writing to the original output URL. At stop, parts are concatenated via AVMutableComposition into a single m4a so the chunking pipeline is unchanged.

### Auto-show panel when a call starts (opt-in)

Settings → Meeting Transcription (Beta) → **Auto-show meeting panel when a call starts**. Vox checks window titles when a supported meeting app or browser becomes active and every few seconds while it is frontmost. Detection continues during a recording. If you close or minimize the controls during recording, Vox respects that choice for the rest of that recording. It pops the floating Meeting panel as soon as it sees a known meeting in progress:

- Teams desktop (`Meeting in`, `Meeting with`, `Meeting compact view`, `Call with`, `(Meeting)`)
- Zoom desktop (`Zoom Meeting`, `Zoom Webinar`)
- Webex desktop (`Webex Meeting`, `Webex Personal Room`)
- Slack huddle, Discord voice/video, Skype call
- Web meetings: Google Meet, Zoom web, Webex web, Teams web (active tab in Chrome / Safari / Edge / Arc / Brave / Firefox)

Recording is **never** auto-started — the user still clicks Record on the panel. Detection requires Screen Recording permission so `CGWindowListCopyWindowInfo` can return window titles. To debug detection, run `swift scripts/dump-windows.swift` from terminal (note: terminal-launched scripts will see empty titles unless you grant Terminal Screen Recording too).

### Meeting summary (opt-out)

Settings → Meeting Transcription (Beta) → **Generate a summary after transcription** (default ON). After Vox finishes transcribing, segments are sent to the configured summary provider and model with a structured prompt; the markdown summary (Summary / Key decisions / Action items) is stored on the transcript and rendered in a disclosure section at the top of the transcript browser. The prompt treats microphone speech as an audio source that may include several people. Summary requests are billed separately by the selected provider and are excluded from Vox's dictation usage estimate. The configured transcript character limit bounds submitted text (60,000 by default). If the selected provider's API key is missing or the call fails, the summary is skipped and the transcript remains available.

## Menu bar icon

| State | Icon | Color |
|---|---|---|
| Idle (prose) | chrome-V on squircle | cyan/teal |
| Idle (command/terminal) | chrome-V on squircle | amber/gold |
| Idle (AI chat) | chrome-V on squircle | violet |
| Starting | V with orange dot badge and Starting… | — |
| Recording | V with red dot badge | — |
| Transcribing | V with orange dot badge, pulsing | — |
| Meeting recording | filled record circle | red, pulsing |
| Meeting processing | waveform circle | orange |
| Error | exclamationmark.triangle | template |

The orange macOS recording indicator dot also appears whenever Vox holds the mic — that's a system privacy feature.

The status menu contains **Dashboard**, **Meeting**, **Paste Last Transcription**, **Settings**, **Check for Updates…**, **Help**, and **Quit Vox**. Dashboard opens the Home view. Paste-last is disabled when no history exists and ignored while dictation is busy.

Remote desktop apps need special paste handling. When Vox is running on the Mac with the VNC/Parsec/RustDesk viewer frontmost, Screen Sharing/VNC and Parsec try System Events text insertion first, then fall back to delayed clipboard sync plus remote Cmd+V and Unicode-backed physical typing. RustDesk uses delayed clipboard sync plus remote Cmd+V first, with the same physical typing fallback. Paste locks the frontmost process at start and aborts if focus drifts (transcript stays on the clipboard). Paste Last Transcription uses the same async target-specific path. Overlapping completed dictations are not guaranteed to serialize their paste operations; keep the destination stable and verify consecutive insertions. Remote-dictation history and caveats are tracked in [docs/remote-dictation-status.md](docs/remote-dictation-status.md).

## Privacy and local data

Dictation audio is sent to OpenAI directly, or through OpenRouter to OpenAI when OpenRouter is selected. Meeting audio is sent to the selected OpenAI
or Deepgram provider (including OpenRouter when selected); optional summaries send meeting text to the configured summary provider. Smart
Cleanup sends the processed dictation, dictionary guidance, and active style
instructions to the configured cleanup provider. AI chat sends the conversation and `chatSystemPrompt` to the configured chat provider when you press
Return. These text services follow the dictation provider by default. Local history encryption does not change provider
processing or retention.

Vox runs without a network cache, so macOS does not save provider requests or
replies to disk.

Transcript history uses authenticated AES-256-GCM encryption with a per-install
key in Keychain. Copying only the encrypted files to another Mac does not
transfer that key. Dictionary and style files, exported text, clipboard contents,
and diagnostics are not encrypted by the transcript store. Exported meeting
text is readable by whichever application receives it.

## Files

- Dictionary: `~/Library/Application Support/Vox/dictionary.json`
- Smart cleanup profile fallback: `~/Library/Application Support/Vox/cleanup-profile.md`; a user-selected external Markdown file can replace it while linked. If the linked file is unreadable, Vox uses the inline fallback. Linked files must be UTF-8 and no larger than 256 KB.
- Encrypted dictation history: `~/Library/Application Support/Vox/DictationHistory/history.enc`
- Temporary dictation recordings: `~/Library/Application Support/Vox/Recordings/` (empty after terminal processing/startup recovery)
- Encrypted meeting transcripts: `~/Library/Application Support/Vox/MeetingTranscripts/<id>/transcript.enc`; opted-in source recordings use `audio.m4a.enc`, `mic.m4a.enc` and `phone.m4a.enc` alongside it
- Logs: `~/Library/Logs/vox.log`

## Log file

```sh
tail -f ~/Library/Logs/vox.log
```

Lines include Fn press/release, AVAudioEngine state, WAV byte counts/RMS/duration,
request timing, transcript character/word counts, suffix-key counts, cost
estimate, hallucination-guard metrics, and meeting lifecycle. Dictated text and
meeting window titles are deliberately excluded from new log entries.

## Project layout

```text
Package.swift            macOS app + VoxCore library; Swift 6 tools, Swift 5 language mode
Resources/               Bundle metadata, entitlements, icons, bundled Quick Help
scripts/                 Setup, signing/build/install, icon and DMG generation, regression runner
Sources/AudioTapShim/    Objective-C exception boundary for audio tap installation
Sources/VoxCore/
  Audio/                 Portable WAV metrics
  Configuration/         Service defaults, overrides and validation
  Dictation/             Shared iOS transcription/post-processing pipeline
  Dictionary/            Entries, defaults, matching, persistence
  History/, Meeting/     Portable transcript data and raw/final comparisons
  Mobile/                UUID-scoped keyboard handoff state
  STT/                   OpenAI transcription, silence/hallucination guards, modes
  Text/                  Formatting, numbers, cleanup, dictionary protection, suffix keys
  Security/, Logging/    Keychain, transcript encryption, diagnostics
  Package.swift          Standalone local package consumed by the iOS project
Sources/vox/
  App/                   macOS menu, dashboard, settings, dictionary, Help, meeting UI, launch/update integration
  Audio/                 Core Audio input selection and AVAudioEngine WAV recording
  Chat/                  AI chat window, in-memory conversation and streaming chat client
  Context/, Hotkey/      Foreground-app mode detection and configurable global hotkeys
  Meeting/               System/mic/process capture, silence trimming, detection, summaries
  STT/                   Deepgram, OpenAI and OpenRouter meeting transcription and recovery
  Text/                  TextInjector and target-specific paste paths
  Util/                  macOS preferences, history, temporary audio, usage, sounds, writing style
  VoxCoreExports.swift   Compatibility import for shared types
Mobile/                  iOS host app, keyboard extension, App Group support, Xcode project
Tests/voxTests/          macOS and shared-core regression coverage
Tests/VoxCoreTests/      Portable pipeline, encryption, and handoff coverage
HANDOFF.md               Current operational status and historical release evidence
docs/codebase-audit.md    Review scope, evidence, and unresolved findings
docs/UPDATING.md          End-user updates and signing/permission recovery
docs/dictation-regression.md  Fixture budgets and CI scope
docs/remote-dictation-status.md  Remote insertion paths and manual gates
docs/realtime-typing-next-phase.md  Deferred inline-typing design
docs/appcast.xml         Public Sparkle feed, changed only when releasing
docs/index.html          GitHub Pages landing page
```

## Testing

```sh
swift test
```

Focused dictation post-processing regression with enforced test budgets:

```sh
./scripts/run-dictation-regression.sh
```

See [docs/dictation-regression.md](docs/dictation-regression.md) for thresholds and CI scope. Unit tests do not verify macOS permissions, actual microphone capture, paste delivery, remote clients, or Sparkle installation; those require a live smoke on the affected Mac. iOS build and device gates are documented in [Mobile/README.md](Mobile/README.md).

## Releasing

Every production update must finish with matching version/build in the installed
app, local and GitHub source, published GitHub DMG, and public Sparkle appcast.
A local-only production build requires an explicit user exception. Packaging and
publication are one delivery; verify the live feed and anonymous DMG download
before reporting completion.

The Sparkle EdDSA private key for signing updates lives only on the Mac mini
(`AKsMini`). Releases must be cut there, even when development happened on the
MacBook.

Before staging a release, inspect both `git diff` and `git status --short`.
Stage an explicit allowlist of source, test, and documentation files; do not
use `git add -A` in a worktree that may contain another task's changes. Keep
Xcode user state, `.build/`, `dist/`, logs, credentials, and runtime data out
of the release commit. A previous release attempt accidentally staged the
entire accumulated worktree, which made the release scope ambiguous and was
stopped before commit.

Before publishing a Sparkle update, compare the candidate bundle's code-signing
requirement with the currently installed release using the commands in
`docs/UPDATING.md`. Treat a changed certificate authority, TeamIdentifier, or
designated requirement as a release gate because macOS may invalidate Vox's
Accessibility and Input Monitoring grants. After installation, perform a real
Fn recording smoke on each target Mac and verify the `Fn press`, cue, recording,
transcription, and paste log entries before calling the update complete.

```sh
# 1. Bump CFBundleShortVersionString + CFBundleVersion in Resources/Info.plist.
#    Exceed both the latest appcast item and installed version/build.
# 2. Build + sign DMG
./scripts/make-dmg.sh
.build/artifacts/sparkle/Sparkle/bin/sign_update dist/Vox.dmg
# → prints sparkle:edSignature="…" length="…"

# 3. Add a new <item> to docs/appcast.xml at the top, with the signature/length above
# 4. Commit, tag, push
git add Resources/Info.plist docs/appcast.xml
git commit --no-gpg-sign -m "release: 0.X.Y — …"
git tag v0.X.Y
git push origin main && git push origin v0.X.Y

# 5. Publish GitHub release with the DMG attached
gh release create v0.X.Y --title "Vox 0.X.Y" --notes "…" dist/Vox.dmg
```

GitHub Pages serves `docs/appcast.xml` at `https://andykumeda.github.io/vox/appcast.xml` (the `SUFeedURL` in `Info.plist`). Pages must remain enabled — disabling it breaks Sparkle for every existing install.

DMG asset URL is `https://github.com/andykumeda/vox/releases/download/v<version>/Vox.dmg`. The repo must remain **public** for anonymous Sparkle download; private repos block unauthenticated asset fetches.

### First-launch on another Mac (no Sparkle)

The DMG is not notarized. Gatekeeper may prevent the first launch even when
the app has an Apple Development signature. After downloading the intended
release, attempt to open `/Applications/Vox.app`, then use **Open Anyway** in
System Settings → Privacy & Security if macOS offers it. Grant the requested
permissions and verify an actual dictation on that Mac.

## Roadmap (not yet)

- SSH-vs-local detection inside a terminal
- Transcription reliability and usability — planned for the next phase; see [the prioritized task ledger](docs/transcription-next-phase.md)
- Real-time inline typing — explicitly deferred; see [the next-phase design](docs/realtime-typing-next-phase.md)
- Separate mode for code editors
- Floating HUD near the cursor
- Homebrew cask
- Developer ID-signed, notarized releases (reduces distribution friction; TCC persistence still requires verification)
- Per-call output token cost tracking (currently estimate is audio-only)
- Mission Control space-switcher via synthesized arrow keystrokes (not verified; signing/notarization alone is not a demonstrated fix)

Service configuration edits use **Save service configuration**. Restart Vox after changing meeting chunk duration; retry delays and other service fields apply to new requests. Custom models/endpoints must support the selected client’s response format.

The iOS host also has dictation and cleanup provider controls, separate provider keys, and service settings. Its experimental App Intent continues to bypass Smart Cleanup. Generic iOS compilation does not verify physical-device permissions or keyboard insertion.

Provider environment overrides are `VOX_DICTATION_PROVIDER`, `VOX_CLEANUP_PROVIDER`, `VOX_SUMMARY_PROVIDER`, `VOX_CHAT_PROVIDER`, and `VOX_MEETING_PROVIDER`. Text providers accept `followDictation`, `openai`, or `openrouter`; dictation accepts `openai` or `openrouter`. Meeting audio accepts `deepgram`, `openai`, `openrouter`, or the documented `automatic` startup selection (Deepgram when its key is configured, otherwise OpenAI). This startup policy never switches providers in response to a request failure.

### Capture reliability and recovery

Vox shows **Starting…** until usable microphone frames arrive, then reports
receiving audio. Missing or stalled frames, conversion errors, and file errors
show **Mic error**, an error sound, and recovery guidance in the menu instead of
silently treating a broken recording as quiet speech. Open the menu and choose
**Restart Vox to reconnect microphone** when needed; this action is unavailable
while dictation processing or a meeting is active. Repeat the failed dictation.
Restart is a recovery action, not a guarantee against USB/Core Audio stalls.
Releasing Fn while capture is still **Starting…**, before its timeout and before
any audio arrives, cancels that empty attempt without a microphone error. Hold
Fn until recording is ready before speaking. Capture that exceeds the timeout
without frames still reports a microphone failure.

`captureHealthTimeout` defaults to 2 seconds in the shared service configuration
(valid range 0.25–30 seconds). Settings → advanced service controls or
`VOX_CAPTURE_HEALTH_TIMEOUT` can override it; environment overrides saved settings.
Quiet frames count as healthy capture. Dictation audio remains temporary; meeting audio follows the opt-in recording retention policy above.

Meeting microphone capture stays continuous during quiet periods. Available
sources are transcribed if another source fails, including Phone/FaceTime for
OpenAI and OpenRouter. Partial capture and dropped-audio warnings are saved with
the meeting and shown in its detail view. OpenRouter meeting network failures
use the configured retry policy. Genuine voiced “thank you” and similar phrases
are no longer unconditionally suppressed.

See [stabilization status](docs/reliability-stabilization.md) and
[competitor evidence](docs/competitor-reliability-evidence.md) for verification
and remaining hardware/comparative checks.

Vox retries temporary meeting provider failures within the configured meeting retry budget, honors OpenRouter Retry-After, and reports persistent failures. Completed Deepgram sources remain visible if a later source fails. If a transcript cannot be saved, Vox alerts you and retries the save before starting another meeting. Available audio for an incomplete meeting is protected across restart, including when recording retention is off.

When the microphone returns no words during a meeting, Vox checks the audio locally for speech. A strong speech detection or consecutive speech-leading windows keep an empty microphone result flagged for review. An isolated weak detection can finish alongside a usable transcript. Vox keeps the original audio encrypted for review until you delete the meeting.
