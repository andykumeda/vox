# Vox — Quick Help

## Getting started

Open the Vox menu-bar icon → **Settings**, save your OpenAI API key (or select **Dictation provider → OpenRouter** and **Save API keys**), and grant Microphone, Input Monitoring, and Accessibility in System Settings → Privacy & Security. Meeting transcription also needs Screen Recording. Use **Save API keys** to store all entered keys. Blank fields keep saved keys. **Clear…** asks before removing a key. For advanced settings, use **Save service configuration**. Restart Vox after changing `meetingChunkDuration`.

The menu contains **Dashboard**, **Meeting**, **Paste Last Transcription**, **Settings**, **Check for Updates…**, **Help**, and **Quit Vox**. Dashboard opens Home with full recent dictations and meetings. Click a meeting to open its transcript. **Quit Vox** stops the app normally; closing a window does not quit it.

## Recording

Hold **Fn** (default) and speak. Release to transcribe.
Switch trigger to **tap-to-toggle** in Settings → Hotkeys if you prefer one-tap-start, one-tap-stop.
A start sound plays before the microphone opens; a stop sound plays after you release. Vox prepares the start cue silently after launch to reduce the first-recording delay. Bluetooth output can still take time to wake. Change or silence either cue in Settings → Sounds. Empty recordings are skipped before transcription when no sustained speech activity is detected; scattered clicks do not count as a speech run.
Choose Settings → Microphone to pin dictation to a specific input device. While Vox runs, it keeps that mic as the macOS default input through output changes and device reconnects, and will not fall back to Bluetooth. When the preferred mic disconnects, Vox temporarily uses the built-in microphone, shows a notice in the menu and tooltip, shows the active built-in microphone as “automatic” in the Settings Input picker, and restores the preferred mic when it reconnects. If a USB mic returns with a changed port-dependent UID, Vox recognizes a single input with the same manufacturer, model, and audio interface; if multiple inputs match, choose the intended microphone again. If no built-in mic is available, recording fails safely. If another app leaves its writable macOS input level below 70%, Vox restores it to 75% before recording; normal levels and devices without software volume controls are unchanged.
OpenRouter keys are available at [openrouter.ai/keys](https://openrouter.ai/keys) and are stored separately in macOS Keychain. Smart Cleanup, meeting summaries and AI chat default to **Follow dictation provider**, so choosing OpenRouter also routes those text requests through OpenRouter. You can explicitly override each text service to OpenAI or OpenRouter. Vox never silently switches providers after a failure.

Dictation uses `gpt-4o-transcribe` by default for accuracy; choose a model preset or configure a custom model in Settings.

Settings includes API/service configuration for endpoints, models, timeouts, service options, and estimated audio prices. Environment overrides take precedence over saved Settings, which take precedence over bundled defaults. Override names use `VOX_` followed by the configuration key converted from camelCase to uppercase snake case (for example, `cleanupTimeout` → `VOX_CLEANUP_TIMEOUT`). Overrides must be in the Vox process environment when it launches. Keys stay in Keychain. Meeting audio still uses the explicitly selected Deepgram, OpenAI Whisper, or OpenRouter provider; it does not follow dictation's provider.

## Modes

- **Prose** — natural sentences, capitalized, with terminal punctuation. Default for most apps. Uses digits for times, small-number ranges (`around four or five` → `around 4 or 5`), exact prices, measurements, and option labels (`$5`, `3 hours`, `1 TB`, `option 1`), while keeping approximate prices idiomatic (`a few hundred dollars`, not `a few $100`). Bare times at a clause end also use digits (`meet at four` → `meet at 4`). Standalone quantities of at least five digits use comma grouping (`300000` → `300,000`). Small ordinary counts remain words (`three apples`). Spoken digit sequences remain separate (`testing one two three` → `Testing 1 2 3.`); they are never added together. Letter-spelled number output such as `F-I-F-T-Y feet` is normalized to `50 feet`. Very large number phrases stay as words when they cannot be converted safely. Empty short toggles are rejected before transcription.
- Prose formatting does not start a sentence with `And`: `. And then …` becomes `, and then …`, and a leading `And` before a full sentence is removed. Smart Cleanup also rejects a newly introduced sentence-initial `And`.
- **Command** — shell-command formatting, including spoken punctuation, numbers, and suffix keys; no automatic capitalization or trailing period. Auto-selected when the focused app is a terminal (Terminal, iTerm, Wave, etc.).
- **AI chat** — dictation opens in a chat window instead of being pasted. See below.

Press your **Mode toggle** hotkey (default `⌃⌥M`) to turn AI chat on. Press it again to return to the mode you were using. Settings → Mode has the same choices: Auto, Always prose and AI chat.

## AI chat

Turn on **AI chat** and dictate a question. Your words appear in a small chat window, where you can edit them before pressing **Return** to send. The reply appears in the same window. Continue by speaking or typing.

- **Return** sends, **Shift-Return** adds a line and **Escape** closes the window.
- Use the stop button to end a reply early and keep the text received so far. If a request fails, **Try Again** sends the same conversation again.
- While the chat window has the keyboard, dictation goes to its message field in every mode.
- Closing the window keeps the conversation. Click **New chat** (the pencil) or quit Vox to clear it. Conversations are never saved to disk, but your dictated words are kept in dictation history, labeled `chat`.
- Speech is formatted as prose. Spoken edits such as **scratch that** work when Smart Cleanup is on. The cleanup model is skipped, because you can edit the text before sending it.

The bottom of the window shows the model and provider your messages go to. Choose the provider under Settings → Text providers → **AI chat**. Under **API and service configuration**, change the model with `openaiChatModel` or `openrouterChatModel`, its instructions with `chatSystemPrompt`, and the longest reply with `chatMaxTokens`. AI chat is billed by that provider and is not part of Vox's usage estimate.

## Smart Cleanup and spoken edits

Enable **Smart cleanup** in Settings → Mode to apply spoken editing triggers and an optional pass using the configured cleanup provider and model. The model may adjust punctuation and capitalization while preserving the words supplied to it. Vox rejects cleanup that adds, removes, or repeats words, increases the semicolon count, or adds a sentence beginning with “And”. Rejected or failed cleanup leaves the pre-cleanup text available for insertion.

Spoken edits run before the model: **scratch that** or **delete that** replaces the previous attempt, and **new paragraph** or **new line** inserts a break. In prose, use a separate sentence for a paragraph or line command. After an unfinished phrase, `scratch that, …` replaces that phrase back to the nearest clause boundary while retaining earlier context; a comma, dash, or ellipsis before the correction marks the unfinished phrase.

To bypass Smart Cleanup and spoken edits for one recording:

- Hold **Option while pressing your record hotkey** (Fn by default).
- Say **verbatim** or **literal** as the first word; Vox removes that prefix.

These shortcuts bypass cleanup. Normal mode formatting, dictionary substitutions, number normalization, and suffix keys still apply, so the inserted result can differ from raw speech-to-text output.

Personalization → **Custom Instructions** lets you save inline guidance or choose a Markdown style file. Vox reads a linked file fresh and sends it with eligible cleanup requests to the selected cleanup provider. The linked file must be UTF-8 text no larger than 256 KB. If it becomes unavailable, Vox uses the saved inline guidance; **Unlink** also returns to that fallback.

## Writing-voice skill

If you already have a writing-voice skill or Markdown style guide, link it under Personalization → **Custom Instructions**; there is no need to generate another one. If you do not have one, **Export Writing-Voice Skill…** creates a self-contained `SKILL.md` for use with Codex, Claude, or another instruction-aware application. The export infers style from attributable raw dictation transcripts before cleanup and uses final text only for raw-vs-final cleanup comparisons. It includes skill metadata, register guidance, observed cadence, cleanup preferences, composition prompts, final checks, and evidence boundaries. It does not include transcript excerpts and does not treat remote or unattributed meeting participants as evidence of your voice.

About 100 prose dictations can produce a rough first pass. For a relatively accurate guide, aim for roughly 500 prose dictations or 10,000–15,000 attributable words across professional, casual, technical, and reflective contexts. Variety matters as much as the raw count. Import the exported Markdown using the destination application's instructions or skill setup. Exporting does not automatically link the file back to Vox.

## Dictionary

Personalization → Dictionary lets you define custom substitutions:
- Spoken `vox` → replacement `Vox` (proper-noun fix in prose).
- Spoken `next field` → replacement `next tab` to insert "next" + Tab key.
- Mode scope: command, prose, or both.
- "Match only at start" anchors to the first word of an utterance.
12 built-in fixups are active behind the scenes (e.g., `ls -shell` → `ls -l`). To silence one, click **Reveal in Finder**, open `dictionary.json`, set `"enabled": false`, save. The change reloads automatically.

## Key-press substitutions

A replacement that ends with one of these words fires that key after pasting:
- `tab` — Tab (needs at least one preceding word)
- `return`, `enter`, `newline` — Return
- `escape`, `esc` — Esc
- `control X` — Ctrl+X (any letter)

## Meetings

Enable **Meeting Transcription (Beta) → Enable Meeting Mode** in Settings and acknowledge participant consent before recording. Vox transcribes meetings by capturing system audio (the people on
the call, mixed by Zoom/Meet/etc) and your local mic in parallel.

- Press the **Meeting hotkey** (default `⇧⌘M`) to toggle the floating Meeting
  panel. Pick **Meeting** from the menu-bar dropdown or select the **Meeting**
  section in the Vox window to open the Meeting view and bring the panel
  forward.
- Click the **green Record disc** to start the session. Click the **red Stop square** to end it.
- Drag the panel by its title bar. Vox remembers its position across reopening and
  restarts and keeps it on an available display. Close or minimize it with the macOS
  window buttons while recording continues. Reopen it with the meeting hotkey or
  **Meeting** menu.
- Choose the provider under Settings → **Meeting Transcription (Beta)**. Deepgram Nova-3 uses a Deepgram API key, transcribes each captured source separately, and labels your microphone by source and remote voices with anonymous speaker labels; OpenAI Whisper uses your OpenAI key and separates your microphone (Microphone) from system audio (Other). OpenRouter uses your saved OpenRouter key with a separate meeting model (default `microsoft/mai-transcribe-2`), converting meeting chunks to mono WAV for upload. Change `openrouterMeetingModel` under **API and service configuration** and click **Save service configuration**. The model must return timestamps. Optional JSON `openrouterMeetingProviderOptions` can enable speaker labels, which remain scoped to each chunk rather than identifying the same person throughout a meeting. Vox retries temporary meeting provider failures within the configured meeting retry budget, honors OpenRouter Retry-After, and reports persistent failures. Completed Deepgram sources remain visible if a later source fails. If a transcript cannot be saved, Vox alerts you and retries the save before starting another meeting. Available audio for an incomplete meeting is protected across restart, including when recording retention is off.
- When you click Stop, Vox transcribes via the configured meeting provider,
  interleaves segments by time, and opens that meeting in the transcript browser.
- Select a saved meeting and click **Copy Transcript** to put its plain-text
  transcript on the clipboard. Use **Export…** to save plain or timestamped text.
  Both actions require text and work with partial results.
- Vox automatically retries eligible failed or incomplete meetings with preserved
  audio at startup, on wake, and periodically (default every hour, configurable as `meetingRecoveryInterval` in seconds under **API and service configuration**). It uses the current meeting provider;
  re-uploading audio may incur additional charges. The existing transcript remains
  available during retry, and original audio stays protected until a replacement is
  saved. Previously deleted audio cannot be recovered.
- A source containing exact digital silence does not block a complete transcript. Quiet or unreadable audio still requires processing. If recovery fails, Vox reports the reason and preserves the original audio.
- Audio for a complete saved transcript is temporary by default. Under Settings →
  **Recordings storage**, enable **Retain encrypted meeting recordings** to keep it
  for **7 / 30 / 90 days** (default **30 days**). Failed, cancelled, empty or
  potentially incomplete meetings keep available audio encrypted until the transcript
  is complete or you delete the meeting, even when normal retention is off.
- Expiry counts from meeting end (start for older records without an end). Changes
  apply to existing recordings; turning retention off deletes eligible audio at the
  next check. Checks run at launch, activation, wake, day changes, after processing
  and storage refresh. Active recording/processing is protected. Deleting a
  meeting deletes its recordings too. Previously deleted audio cannot be recovered.
- Recordings are encrypted locally with the Keychain history key after processing;
  capture/upload files are temporarily unencrypted. Encryption/deletion failures
  preserve files for retry and produce a meeting warning and Settings storage error.
  Unreadable metadata preserves audio until disk/Keychain access is restored.
  Playback and audio export remain unavailable. Raw provider segments,
  final displayed segments and summaries remain in encrypted transcript files.

### Permissions for Meetings

- **Screen Recording** — required for system-audio capture via ScreenCaptureKit.
- **Microphone** — required for the local-mic stream.
Grant both in System Settings → Privacy & Security.

### Auto-show meeting panel

Settings → Meeting Transcription (Beta) → **Auto-show meeting panel when a call starts**. When
on, Vox checks as soon as a supported meeting app or browser becomes active and
every few seconds while it is frontmost. Detection can show controls during recording.
Closing or minimizing them during recording keeps them dismissed for that recording.
It pops the floating panel as soon as a known meeting is detected:
- Teams (desktop + new "work or school" variant)
- Zoom desktop
- Webex desktop
- Slack huddle
- Discord voice/video call
- Skype call
- Google Meet, Microsoft Teams web, Zoom web, Webex web (active tab in
  Chrome / Safari / Edge / Arc / Brave / Firefox)

Recording is **never** auto-started — you still click Record on the
panel when you're ready. Disable any time in Settings.

### Meeting summary

Settings → Meeting Transcription (Beta) → **Generate a summary after transcription**
(default on). After Vox finishes transcribing, it sends the segments
to the configured summary provider and model and stores a markdown summary with key decisions and
action items. The microphone label identifies the audio source and can include multiple voices. The summary appears at the top of the transcript browser
(click the **Summary** disclosure to expand). Summary requests respect the configured transcript character limit (60,000 by default) and are
billed separately by the selected provider; Vox's dictation usage estimate excludes them.
Without the selected provider's key or if summarization fails, the transcript remains available
without a summary.

### Quality tips

- Muting a microphone in your meeting app does not mute Vox's separate local
  capture. Check the microphone source before recording. Repeated or invented
  phrases can come from silence; Vox filters known patterns, but review the
  transcript before relying on it.
- Whisper invents filler phrases ("you", "thanks for watching", "subscribe")
  on silent leading audio. The OpenAI meeting path filters known patterns
  after transcription; silent meeting audio can still be uploaded.
- macOS sometimes lets the mic input go silent mid-meeting (Teams renegotiates
  format, USB power management suspends the device, another app grabs
  exclusive access). Vox runs a watchdog every second and after 30 s of
  consecutive silence it tears down the recorder and starts a fresh one. Look
  for `MeetingMicCapture: 30s of silence → restarting recorder` in
  `~/Library/Logs/vox.log` if you suspect the mic dropped during a call.

## Hotkeys

Settings → Hotkeys lets you rebind:
- **Record dictation** (default Fn, press-and-hold).
- **Toggle mode** (default `⌃⌥M`, tap — turns AI chat on, or returns to the previous mode).
- **Meeting panel** (default `⇧⌘M`, tap — toggles the floating Meeting panel).
- **Paste last transcription** (disabled by default — pick a combo to enable).
  Re-pastes the most recent dictation into the focused app. Also available
  from the Vox menu bar → "Paste Last Transcription".

If two enabled actions use the same shortcut, Settings names both. Change or
disable one. **Reset hotkeys to defaults** restores all four assignments.

## History and privacy

**Clear dictations…** asks before permanently deleting raw and final dictations
on this Mac. If Vox cannot read the file, it preserves it. **Reset totals…**
clears usage counters separately. Neither action deletes meetings.

Dashboard → Home shows recent dictations. **Raw vs final** appears only when the original speech-to-text result differs from the final text; identical results have no disclosure. Audio is deleted after processing, so this comparison cannot establish what was actually spoken.

Dictation and meeting history are encrypted locally with a key in macOS Keychain. Settings → **Dictation history** controls dictation retention (Forever, 1 year, 90 days, or 30 days). Vox checks for expired dictations on save, launch, activation, wake, calendar day changes and when you change this setting. Shortening retention can remove older dictations immediately. These choices do not delete saved meeting transcripts; delete meetings in the Meeting view when needed.

Dictation audio goes to OpenAI directly, or through OpenRouter to OpenAI when selected. Meeting audio goes to the selected transcription provider; optional summaries and Smart Cleanup send text to their configured providers, following the dictation provider by default. AI chat sends the conversation to its configured provider each time you press Return. Vox does not cache these requests or replies on disk. Local encryption does not control provider retention. The dictionary, style files, copied text, and exported meeting files remain ordinary readable data. Copying only encrypted history files to a different Mac does not copy their Keychain encryption key.

Settings → **Paste behavior** keeps the latest transcription on the clipboard by default. If you turn this off, Vox restores the previous clipboard text after local paste only when no other app has changed the clipboard. Remote insertion keeps the transcription on the clipboard because synchronization can take longer.

## Updates

Use the menu → **Check for Updates…**. Your saved settings and API keys remain in place. If hotkeys or paste stop working after an update, confirm Vox is enabled in both Input Monitoring and Accessibility, then quit and reopen it. Check Microphone and, for meetings, Screen Recording as needed. A real short dictation verifies that the updated app can record and insert text.

## Files

- Dictionary: `~/Library/Application Support/Vox/dictionary.json`
- Smart cleanup fallback: `~/Library/Application Support/Vox/cleanup-profile.md`; a linked external Markdown file replaces it while selected.
- Encrypted dictation history: `~/Library/Application Support/Vox/DictationHistory/history.enc`
- Temporary dictation recordings: `~/Library/Application Support/Vox/Recordings/`
- Encrypted meeting transcripts: `~/Library/Application Support/Vox/MeetingTranscripts/<id>/transcript.enc`
- Logs: `~/Library/Logs/vox.log`
- Auto-relaunch agent: `~/Library/LaunchAgents/com.andykumeda.vox.plist`

## Troubleshooting

- **Vox disappears after a crash** — launch it once from the app bundle. Vox
  installs a per-user LaunchAgent that restarts abnormal exits automatically.
- **Paste fails silently** — make sure Vox launched via `open /Applications/Vox.app`,
  not the binary directly. TCC attributes Accessibility permissions to the
  launching process.
- **Remote desktop paste fails** — Screen Sharing/VNC and Parsec try System
  Events text insertion first, then fall back to delayed clipboard sync plus
  remote Cmd+V and Unicode-backed physical typing. RustDesk uses delayed
  clipboard sync plus remote Cmd+V first, with the same physical typing
  fallback. Paste locks the target process and aborts if focus drifts (text
  stays on the clipboard).
- **Text appears slowly after recording** — check `~/Library/Logs/vox.log` for
  `dictation timing`, `transcription request model=...`,
  `transcription api key read elapsed=...`, and `transcription http attempt`
  lines. A slow first dictation after relaunch can be Keychain warming; longer
  waits after that usually mean the transcription request or network path
  is slow. The `timeout=...` value scales up for longer WAVs, and
  `resource_timeout=...` is the remaining hard deadline shared by the request
  and any retry. Smart Cleanup can add a smaller second wait. Hold Option while
  pressing Fn, or start with "verbatim", to skip Smart Cleanup for one recording.
  Routine transcript diagnostics log character/word counts rather than transcript
  bodies; provider and system failures are also recorded as errors.
- **Wrong transcription plus delayed start/stop sounds** — pin the intended
  USB/studio mic under Settings → Microphone. Vox keeps that input as the macOS
  default while it runs, including across output changes, and fails safely if
  it is unavailable instead of switching to Bluetooth. An `inputFormat
  sampleRate=8000.0` log indicates a Bluetooth-route transition; Vox retries
  once when the hardware format changes during startup.
  Bluetooth output can still delay the cue while the speaker wakes.
- **Fn key doesn't fire** — confirm Vox has Input Monitoring and Accessibility
  access. If the Globe key opens another macOS action, set System Settings →
  Keyboard → "Press 🌐 key to" to **Do Nothing**. Restart Vox after changing
  permissions.
- **Wrong transcription on short phrases** — add a Dictionary entry to fix
  the specific misfire (e.g., spoken `-shell` → `-l`).
- **Meeting recording starts but mic is silent** — happens when another app
  (or a prior meeting session) left CoreAudio holding the input device.
  Quitting Vox + reselecting the input device in System Settings → Sound
  can help; restart Vox and verify a new recording afterward.
- **Dictation captures silence after a meeting** — check the selected microphone
  and its input level in System Settings → Sound. Vox restores a pinned input
  below 70% to 75% when the device supports software gain. Persistently silent
  captures can also indicate a route or permission problem; reselect the input,
  restart Vox, and verify a new short recording.

Service configuration edits use **Save service configuration**. Restart Vox after changing meeting chunk duration; retry delays and other service fields apply to new requests. Custom models/endpoints must support the selected client’s response format.

The iOS host also has dictation and cleanup provider controls, separate provider keys, and service settings. Its experimental App Intent continues to bypass Smart Cleanup. Generic iOS compilation does not verify physical-device permissions or keyboard insertion.

Provider environment overrides are `VOX_DICTATION_PROVIDER`, `VOX_CLEANUP_PROVIDER`, `VOX_SUMMARY_PROVIDER`, `VOX_CHAT_PROVIDER`, and `VOX_MEETING_PROVIDER`. Text providers accept `followDictation`, `openai`, or `openrouter`; dictation accepts `openai` or `openrouter`. Meeting audio accepts `deepgram`, `openai`, `openrouter`, or the documented `automatic` startup selection (Deepgram when its key is configured, otherwise OpenAI). This startup policy never switches providers in response to a request failure.

## Recording starts but no text appears

**Starting…** means Vox is waiting for usable microphone audio. **Mic error**
means capture failed, rather than ordinary silence. Open the Vox menu for the
reason and **Restart Vox to reconnect microphone**. Restart is disabled while
another dictation is processing or a meeting is active. You can also reconnect
the microphone or choose another input in Settings, then repeat the recording.
No audio can be recovered from a recording that captured no samples.
If you release Fn during **Starting…** before the capture timeout, the empty
attempt is canceled without a microphone error. Hold Fn until recording is ready
before speaking. Missing audio after the timeout still reports a failure.

Quiet meeting periods no longer restart the microphone. If a source fails or
system audio drops buffers, the saved meeting shows a partial-capture warning;
Vox transcribes the remaining usable sources. Phone/FaceTime audio is included
for OpenAI and OpenRouter as well as Deepgram.

Advanced service setting `captureHealthTimeout` controls how long missing audio
is tolerated (default 2 seconds, range 0.25–30); quiet audio still counts as
healthy. The environment override is `VOX_CAPTURE_HEALTH_TIMEOUT`.

When the microphone returns no words during a meeting, Vox checks the audio locally for speech. A strong speech detection or consecutive speech-leading windows keep an empty microphone result flagged for review. An isolated weak detection can finish alongside a usable transcript. Vox keeps the original audio encrypted for review until you delete the meeting.
