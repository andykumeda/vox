import AppKit
import Carbon.HIToolbox
import CoreGraphics
import SwiftUI
import UniformTypeIdentifiers

struct RecordingStorageUsage: Equatable, Sendable {
    let dictationBytes: UInt64
    let meetingBytes: UInt64

    static func load() async -> RecordingStorageUsage {
        await Task.detached(priority: .utility) {
            RecordingStorageUsage(
                dictationBytes: RecordingArchive.diskBytes(),
                meetingBytes: MeetingTranscriptStore().audioDiskBytes()
            )
        }.value
    }

    func formatted() -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useMB, .useGB]
        formatter.countStyle = .file
        return formatted { formatter.string(fromByteCount: $0) }
    }

    func formatted(_ formatBytes: (Int64) -> String) -> String {
        let dictation = formatBytes(Int64(clamping: dictationBytes))
        let meetings = formatBytes(Int64(clamping: meetingBytes))
        return "On disk now: \(dictation) dictation, \(meetings) meetings."
    }
}

enum APIKeySettingsSaver {
    typealias Entry = (name: String, value: String, save: (String) throws -> Void)

    static func save(_ entries: [Entry]) -> String {
        var saved: [String] = []
        var failed: [String] = []
        for entry in entries {
            let value = entry.value.trimmingCharacters(in: .whitespacesAndNewlines)
            // Blank fields must not overwrite a key that could not be loaded.
            guard !value.isEmpty else { continue }
            do {
                try entry.save(value)
                saved.append(entry.name)
            } catch {
                failed.append(entry.name)
            }
        }
        var messages: [String] = []
        if !saved.isEmpty { messages.append("Saved: \(saved.joined(separator: ", ")).") }
        if !failed.isEmpty { messages.append("Couldn’t save: \(failed.joined(separator: ", ")). Try again.") }
        return messages.isEmpty ? "No API keys to save." : messages.joined(separator: " ")
    }
}

struct APIKeyField: View {
    let provider: String
    let link: String
    let keychain: KeychainStore
    @Binding var value: String
    @Binding var message: String?
    @State private var revealed = false
    @State private var confirmingClear = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("\(provider) API key").font(.headline)
                if let destination = URL(string: link) {
                    Link("Get a key", destination: destination)
                        .accessibilityLabel("Get a \(provider) API key")
                }
            }
            HStack {
                Group {
                    if revealed { TextField("\(provider) API key", text: $value) }
                    else { SecureField("\(provider) API key", text: $value) }
                }
                .textFieldStyle(.roundedBorder)
                Button(revealed ? "Hide" : "Show") { revealed.toggle() }
                    .accessibilityLabel("\(revealed ? "Hide" : "Show") \(provider) API key")
                Button("Clear…") { confirmingClear = true }
                    .accessibilityLabel("Clear \(provider) API key")
            }
        }
        .alert("Remove the \(provider) API key?", isPresented: $confirmingClear) {
            Button("Cancel", role: .cancel) {}
            Button("Remove", role: .destructive) {
                do {
                    try keychain.delete()
                    revealed = false
                    value = ""
                    message = "\(provider) key removed."
                } catch {
                    message = "Couldn’t remove the \(provider) key. Check Keychain access and try again."
                }
            }
        } message: {
            Text("Requests to \(provider) will need a new key on this Mac.")
        }
        .onDisappear { revealed = false }
    }
}

struct DictationHistorySettings: View {
    @State private var retention = AppSettings.dictationHistoryRetention
    @State private var confirmingClear = false
    @State private var message: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Dictation history").font(.headline)
            HStack {
                Picker("Keep entries for", selection: $retention) {
                    ForEach(DictationHistoryRetention.allCases, id: \.self) { option in
                        Text(option.displayName).tag(option)
                    }
                }
                .frame(maxWidth: 270, alignment: .leading)
                .onChange(of: retention) {
                    AppSettings.dictationHistoryRetention = $0
                    DictationHistoryStore.shared.pruneExpired(retention: $0)
                    message = nil
                }
                Spacer()
                Button("Clear dictations…") { confirmingClear = true }
                    .alert("Clear all saved dictations?", isPresented: $confirmingClear) {
                        Button("Cancel", role: .cancel) {}
                        Button("Clear dictations", role: .destructive) {
                            DictationHistoryStore.shared.clear { success in
                                message = success ? "Dictation history cleared."
                                    : "Couldn’t clear dictations. Check storage and Keychain access."
                            }
                        }
                    } message: {
                        Text("This permanently deletes both raw and final dictations on this Mac. Meeting transcripts and usage totals stay in place.")
                    }
            }
            Text("A shorter retention period can delete older dictations immediately. Meetings are kept separately.")
                .font(.caption).foregroundStyle(.secondary)
            if let message { Text(message).font(.callout) }
        }
    }
}

struct SettingsView: View {
    @State private var dictationProvider = AppSettings.dictationProvider
    @State private var openRouterKey = ""
    private let openRouterKeychain = KeychainStore(account: "openrouter-api-key")
    @State private var apiKey: String = ""
    @State private var savedMessage: String?
    @State private var deepgramKey: String = ""
    @State private var meetingProvider: MeetingProvider = AppSettings.meetingProvider
    @State private var startSound: SystemAlertSound = AppSettings.startSound
    @State private var stopSound: SystemAlertSound = AppSettings.stopSound
    @State private var errorSound: SystemAlertSound = AppSettings.errorSound
    @State private var audioInputDevices: [AudioInputDevice] = AudioInputDevices.available()
    @State private var usingBuiltInFallback = PinnedAudioInputMonitor.shared.isUsingBuiltInFallback
    @State private var audioInputDeviceUID: String = AppSettings.audioInputDeviceUID ?? ""
    @State private var keepOnClipboard: Bool = AppSettings.keepTranscriptionOnClipboard
    @State private var modeOverride: ModeOverride = AppSettings.modeOverride
    @State private var smartCleanup: Bool = AppSettings.smartCleanupEnabled
    @State private var meetingMode: Bool = AppSettings.meetingModeEnabled
    @State private var meetingConsent: Bool = AppSettings.meetingConsentAcknowledged
    @State private var autoShowMeetingPanel: Bool = AppSettings.autoShowMeetingPanel
    @State private var meetingSummaryEnabled: Bool = AppSettings.meetingSummaryEnabled
    @State private var meetingBackendStatus: MeetingBackendStatus = MeetingPreflight.backendStatusProvider()
    @State private var model: TranscriptionModel = AppSettings.transcriptionModel
    @State private var totals: UsageTotals = UsageTracker.totals()
    @State private var confirmingUsageReset = false
    @State private var retainMeetingRecordings = AppSettings.retainMeetingRecordings
    @State private var meetingRecordingRetentionDays = AppSettings.meetingRecordingRetentionDays
    @State private var recordingMaintenanceMessage: String?
    @State private var storageUsageLine = "Calculating disk usage…"
    @State private var isRefreshingStorageUsage = false
    let keychain: KeychainStore
    private let deepgramKeychain = KeychainStore(account: "deepgram-api-key")

    var body: some View {
        ScrollView {
        VStack(alignment: .leading, spacing: 16) {
            Text("Settings")
                .font(.title2)
                .fontWeight(.semibold)

            VStack(alignment: .leading, spacing: 6) {
                Text("Dictation provider").font(.headline)
                Picker("Dictation provider", selection: $dictationProvider) {
                    ForEach(DictationProvider.allCases, id: \.self) { provider in
                        Text(provider.displayName).tag(provider)
                    }
                }
                .labelsHidden()
                .onChange(of: dictationProvider) { AppSettings.dictationProvider = $0 }
                Text("Select the provider for dictation audio. Text providers and service configuration are below.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            ServiceSettingsView()

            APIKeyField(provider: "OpenRouter", link: "https://openrouter.ai/keys",
                        keychain: openRouterKeychain, value: $openRouterKey, message: $savedMessage)
            APIKeyField(provider: "OpenAI", link: "https://platform.openai.com/api-keys",
                        keychain: keychain, value: $apiKey, message: $savedMessage)
            APIKeyField(provider: "Deepgram", link: "https://console.deepgram.com",
                        keychain: deepgramKeychain, value: $deepgramKey, message: $savedMessage)

            VStack(alignment: .leading, spacing: 6) {
                Button("Save API keys") { saveAPIKeys() }
                    .keyboardShortcut(.defaultAction)
                if let message = savedMessage {
                    Text(message).foregroundStyle(.secondary)
                }
                Text("Vox saves entered keys in macOS Keychain. Blank fields keep saved keys. API and service configuration has its own Save button.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Text("Model")
                    .font(.headline)
                if dictationProvider == .openai {
                    Picker("Dictation model", selection: $model) {
                        ForEach(TranscriptionModel.allCases, id: \.self) { m in
                            Text(m.displayName).tag(m)
                        }
                    }
                    .labelsHidden()
                    .onChange(of: model) { newValue in
                        AppSettings.transcriptionModel = newValue
                    }
                } else {
                    Text(AppSettings.dictationModel)
                }
                Text(dictationProvider == .openrouter
                    ? "Usage cost is an estimate. Check OpenRouter Activity for actual token-based charges."
                    : String(format: "≈ $%.4f / minute of audio", model.usdPerMinute))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Text("Usage (lifetime)")
                    .font(.headline)
                Text("Calls: \(totals.calls)   Words: \(totals.words)")
                    .font(.system(.body, design: .monospaced))
                Text(String(format: "Audio: %.1f min   Cost: $%.3f",
                            totals.audioSeconds / 60.0, totals.usd))
                    .font(.system(.body, design: .monospaced))
                HStack {
                    Button("Refresh") { totals = UsageTracker.totals() }
                    Button("Reset totals…") { confirmingUsageReset = true }
                        .alert("Reset lifetime usage totals?", isPresented: $confirmingUsageReset) {
                            Button("Cancel", role: .cancel) {}
                            Button("Reset totals", role: .destructive) {
                                UsageTracker.reset()
                                totals = UsageTracker.totals()
                            }
                        } message: {
                            Text("This resets the counters and estimated cost on this Mac. Your history stays in place.")
                        }
                }
                Text("The estimate uses audio duration and the configured rate. Cleanup, AI chat, summaries and separately billed tokens are excluded.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Text("Mode")
                    .font(.headline)
                Picker("Dictation mode", selection: Binding(
                    get: { modeOverride },
                    set: { newValue in
                        modeOverride = newValue
                        AppSettings.modeOverride = newValue
                    }
                )) {
                    ForEach(ModeOverride.allCases, id: \.self) { m in
                        Text(m.displayName).tag(m)
                    }
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                Text("Auto: dictation in Terminal/iTerm/Wave/etc gets command formatting (no period, no caps, dash/NATO/control); other apps get prose with sentence punctuation. Always prose: every dictation is formatted as prose. AI chat: dictation opens in a chat window where you can edit it, then press Return to send it to the AI chat provider above. The mode-toggle hotkey switches AI chat on and off.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Toggle("Smart Cleanup (prose mode): apply spoken corrections and refine punctuation", isOn: Binding(
                    get: { smartCleanup },
                    set: { newValue in
                        smartCleanup = newValue
                        AppSettings.smartCleanupEnabled = newValue
                    }
                ))
                Text("Spoken corrections and layout commands run first. Then the configured text model may adjust punctuation and capitalization while preserving every remaining word. Adds a small API cost and processing delay.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

            }

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Text("Meeting Transcription (Beta)")
                    .font(.headline)
                Toggle("Enable Meeting Mode", isOn: Binding(
                    get: { meetingMode },
                    set: { newValue in
                        meetingMode = newValue
                        AppSettings.meetingModeEnabled = newValue
                        NotificationCenter.default.post(name: .meetingModeChanged, object: nil)
                        // Surface the Screen Recording prompt the first time Meeting Mode is enabled.
                        // CGRequestScreenCaptureAccess is a one-shot system prompt; if already
                        // decided (granted or denied), the call is a no-op.
                        if newValue && !CGPreflightScreenCaptureAccess() {
                            _ = CGRequestScreenCaptureAccess()
                        }
                        meetingBackendStatus = MeetingPreflight.backendStatusProvider()
                    }
                ))
                Text("Enables recording from the Meeting panel. Open Meeting from the menu or use the meeting hotkey, then click Record or Stop. Off by default.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                if meetingMode {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Transcription provider")
                            .font(.subheadline)
                        Picker("Meeting transcription provider", selection: Binding(
                            get: { meetingProvider },
                            set: { newValue in
                                meetingProvider = newValue
                                AppSettings.meetingProvider = newValue
                            }
                        )) {
                            ForEach(MeetingProvider.allCases, id: \.self) { p in
                                Text(p.displayName).tag(p)
                            }
                        }
                        .labelsHidden()
                        Text("Deepgram diarizes individual speakers. OpenAI Whisper and OpenRouter separate your mic (Microphone) from system audio (Other). OpenRouter uses your saved OpenRouter key; choose its meeting model and optional speaker-label options under API and service configuration. Labels from separate chunks do not identify the same person.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(String(format: "≈ $%.2f / hour of audio (mic + system audio billed separately, so ~2× meeting length)", meetingProvider.usdPerHour))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Toggle("I acknowledge meeting audio will be captured and sent to the selected transcription provider", isOn: Binding(
                        get: { meetingConsent },
                        set: { newValue in
                            meetingConsent = newValue
                            AppSettings.meetingConsentAcknowledged = newValue
                        }
                    ))
                    Text("Required once before the first meeting capture. Confirm with all participants per local consent law.")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    HStack(spacing: 6) {
                        Image(systemName: meetingBackendStatus.available ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                            .foregroundStyle(meetingBackendStatus.available ? .green : .orange)
                        Text(meetingBackendStatus.detail)
                            .font(.caption)
                    }

                    Toggle("Auto-show meeting panel when a call starts", isOn: Binding(
                        get: { autoShowMeetingPanel },
                        set: { newValue in
                            autoShowMeetingPanel = newValue
                            AppSettings.autoShowMeetingPanel = newValue
                        }
                    ))
                    Text("Vox checks window titles for supported calls and shows the controls. Recording starts only when you click Record.")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Toggle("Generate a summary after transcription", isOn: Binding(
                        get: { meetingSummaryEnabled },
                        set: { newValue in
                            meetingSummaryEnabled = newValue
                            AppSettings.meetingSummaryEnabled = newValue
                        }
                    ))
                    Text("Vox sends the transcript to your selected summary provider. The summary appears above the transcript. Provider charges may apply.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Text("Recordings storage")
                    .font(.headline)
                Toggle("Retain encrypted meeting recordings", isOn: Binding(
                    get: { retainMeetingRecordings },
                    set: { value in
                        retainMeetingRecordings = value
                        AppSettings.retainMeetingRecordings = value
                        Task { await refreshStorageUsage() }
                    }
                ))
                Picker("Keep meeting recordings for", selection: Binding(
                    get: { meetingRecordingRetentionDays },
                    set: { value in
                        meetingRecordingRetentionDays = value
                        AppSettings.meetingRecordingRetentionDays = value
                        Task { await refreshStorageUsage() }
                    }
                )) {
                    ForEach(MeetingRecordingRetentionDays.allCases, id: \.self) { days in
                        Text(days.displayName).tag(days)
                    }
                }
                .disabled(!retainMeetingRecordings)
                Text(retainMeetingRecordings
                     ? "Audio for meetings with a complete saved transcript is retained for \(meetingRecordingRetentionDays.rawValue) days after meeting end. Audio for incomplete, failed or cancelled meetings is protected until the transcript is complete or you delete the meeting."
                     : "Audio for meetings with a complete saved transcript is deleted after processing. Audio for incomplete, failed or cancelled meetings is protected until the transcript is complete or you delete the meeting.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("Vox automatically retries eligible incomplete meetings at startup, on wake, and periodically using the current meeting provider. Retries send audio to that provider and may incur charges. The existing transcript remains available while Vox retries, and original audio stays protected until a replacement is saved.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("Capture and upload files are temporarily unencrypted. If encryption or deletion fails, files are preserved for retry and a warning appears in the meeting. Playback and audio export are not available. Dictation audio remains temporary; meeting transcripts stay until deleted.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if let recordingMaintenanceMessage {
                    Text(recordingMaintenanceMessage).font(.caption).foregroundStyle(.orange)
                }
                Text("Previously deleted recordings cannot be restored.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                HStack(spacing: 6) {
                    Text(storageUsageLine)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if isRefreshingStorageUsage {
                        ProgressView()
                            .controlSize(.small)
                            .accessibilityLabel("Calculating recordings storage")
                    }
                    Button("Refresh") {
                        Task { await refreshStorageUsage() }
                    }
                    .controlSize(.small)
                    .disabled(isRefreshingStorageUsage)
                }
            }

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Text("Paste behavior")
                    .font(.headline)
                Toggle("Keep transcription on clipboard after paste", isOn: Binding(
                    get: { keepOnClipboard },
                    set: { newValue in
                        keepOnClipboard = newValue
                        AppSettings.keepTranscriptionOnClipboard = newValue
                    }
                ))
                Text("When on, the transcribed text stays on your clipboard so you can Cmd+V again if focus moved away. Your prior clipboard contents are overwritten.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Divider()

            DictationHistorySettings()

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Text("Updates")
                    .font(.headline)
                Button("Check for Updates…") {
                    UpdaterAccess.checkForUpdates()
                }
                Text("Vox checks automatically once per day. Use this to check immediately.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Text("Permissions")
                    .font(.headline)
                Button("Open Accessibility Settings") {
                    NSWorkspace.shared.open(URL(string:
                        "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
                }
                Button("Open Input Monitoring Settings") {
                    NSWorkspace.shared.open(URL(string:
                        "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent")!)
                }
                Button("Open Microphone Settings") {
                    NSWorkspace.shared.open(URL(string:
                        "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone")!)
                }
                Button("Open Screen Recording Settings") {
                    NSWorkspace.shared.open(URL(string:
                        "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")!)
                }
                Text("Screen Recording is needed only for Meeting Mode system-audio capture.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Text("Microphone")
                    .font(.headline)
                HStack {
                    Picker("Input", selection: $audioInputDeviceUID) {
                        Text("System Default").tag("")
                        ForEach(audioInputDevices) { device in
                            Text(device.displayName).tag(
                                device.id == preferredAudioInput?.id ? audioInputDeviceUID : device.uid
                            )
                        }
                        if !audioInputDeviceUID.isEmpty,
                           preferredAudioInput == nil {
                            Text(usingBuiltInFallback
                                 ? "\(audioInputDevices.first(where: { $0.isSystemDefault })?.name ?? "Built-in microphone") (automatic)"
                                 : "Preferred microphone unavailable")
                                .tag(audioInputDeviceUID)
                        }
                    }
                    .onChange(of: audioInputDeviceUID) { newValue in
                        AppSettings.audioInputDeviceUID = newValue.isEmpty ? nil : newValue
                        PinnedAudioInputMonitor.shared.reassertPinnedInput(
                            reason: "microphone setting changed"
                        )
                    }
                    Button("Refresh") {
                        refreshAudioInputs()
                    }
                    .controlSize(.small)
                }
                if let active = audioInputDevices.first(where: { $0.isSystemDefault }) {
                    Text("Active input: \(active.name)\(usingBuiltInFallback ? " (automatic)" : "")")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if audioInputDeviceUID.isEmpty {
                    Text("System Default follows macOS input changes.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else if let selected = preferredAudioInput {
                    Text("Preferred: \(selected.name). If disconnected, Vox uses the built-in microphone and restores this device when it reconnects.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    Text(usingBuiltInFallback
                         ? "Using the built-in microphone automatically. Vox remembers your preferred microphone and switches back when it reconnects."
                         : "The preferred microphone is unavailable. No built-in microphone is active.")
                        .font(.caption)
                        .foregroundStyle(usingBuiltInFallback ? Color.secondary : Color.orange)
                }
            }

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Text("Sounds")
                    .font(.headline)
                soundRow("Start recording", selection: $startSound) {
                    AppSettings.startSound = $0
                }
                soundRow("Stop recording", selection: $stopSound) {
                    AppSettings.stopSound = $0
                }
                soundRow("Error", selection: $errorSound) {
                    AppSettings.errorSound = $0
                }
                Text("The start sound plays before the microphone opens so it stays audible. Choose None to silence a cue.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Divider()

            HotkeySettingsView()
        }
        .padding(20)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onAppear {
            dictationProvider = AppSettings.dictationProvider
            openRouterKey = openRouterKeychain.read() ?? ""
            apiKey = keychain.read() ?? ""
            deepgramKey = deepgramKeychain.read() ?? ""
            totals = UsageTracker.totals()
            model = AppSettings.transcriptionModel
            keepOnClipboard = AppSettings.keepTranscriptionOnClipboard
            modeOverride = AppSettings.modeOverride
            smartCleanup = AppSettings.smartCleanupEnabled
            meetingMode = AppSettings.meetingModeEnabled
            meetingConsent = AppSettings.meetingConsentAcknowledged
            autoShowMeetingPanel = AppSettings.autoShowMeetingPanel
            meetingSummaryEnabled = AppSettings.meetingSummaryEnabled
            meetingProvider = AppSettings.meetingProvider
            meetingBackendStatus = MeetingPreflight.backendStatusProvider()
            startSound = AppSettings.startSound
            stopSound = AppSettings.stopSound
            errorSound = AppSettings.errorSound
            refreshAudioInputs()
            audioInputDeviceUID = AppSettings.audioInputDeviceUID ?? ""
        }
        .onReceive(NotificationCenter.default.publisher(for: .audioInputDevicesChanged).receive(on: RunLoop.main)) { _ in
            refreshAudioInputs()
        }
        .task {
            await refreshStorageUsage()
        }
    }

    private func refreshAudioInputs() {
        audioInputDevices = AudioInputDevices.available()
        usingBuiltInFallback = PinnedAudioInputMonitor.shared.isUsingBuiltInFallback
    }

    private var preferredAudioInput: AudioInputDevice? {
        AudioInputDevices.preferredDevice(forUID: audioInputDeviceUID, in: audioInputDevices)
    }

    private func soundRow(
        _ title: String,
        selection: Binding<SystemAlertSound>,
        onChange: @escaping (SystemAlertSound) -> Void
    ) -> some View {
        HStack {
            Text(title)
            Spacer()
            Picker("", selection: Binding(
                get: { selection.wrappedValue },
                set: { newValue in
                    selection.wrappedValue = newValue
                    onChange(newValue)
                }
            )) {
                ForEach(SystemAlertSound.allCases) { sound in
                    Text(sound.displayName).tag(sound)
                }
            }
            .labelsHidden()
            .frame(maxWidth: 160)
            .accessibilityLabel(title)
            Button {
                SoundPlayer.shared.play(selection.wrappedValue)
            } label: {
                Image(systemName: "speaker.wave.2.fill")
            }
            .buttonStyle(.borderless)
            .disabled(selection.wrappedValue == .none)
            .accessibilityLabel("Preview \(title) sound")
        }
    }

    private func saveAPIKeys() {
        apiKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        openRouterKey = openRouterKey.trimmingCharacters(in: .whitespacesAndNewlines)
        deepgramKey = deepgramKey.trimmingCharacters(in: .whitespacesAndNewlines)
        savedMessage = APIKeySettingsSaver.save([
            ("OpenAI", apiKey, keychain.save),
            ("OpenRouter", openRouterKey, openRouterKeychain.save),
            ("Deepgram", deepgramKey, deepgramKeychain.save),
        ])
    }

    @MainActor
    private func refreshStorageUsage() async {
        // Every policy change must get its own cleanup pass, even during a refresh.
        isRefreshingStorageUsage = true
        defer { isRefreshingStorageUsage = false }

        let failures = await Task.detached(priority: .utility) {
            MeetingTranscriptStore().applyAudioRetention()
        }.value
        recordingMaintenanceMessage = failures == 0 ? nil : "Audio could not be maintained for \(failures) meeting(s). Files were preserved; check disk access and Keychain, then Refresh."
        let usage = await RecordingStorageUsage.load()
        guard !Task.isCancelled else { return }
        storageUsageLine = usage.formatted()
    }
}

struct CustomInstructionsView: View {
    @State private var instructions: String
    @State private var message: String?
    @State private var linkedFileName: String?

    private let store: CleanupProfileStore
    private let styleSource: WritingStyleSourceStore

    init(
        store: CleanupProfileStore = .shared,
        styleSource: WritingStyleSourceStore = .shared
    ) {
        self.store = store
        self.styleSource = styleSource
        _instructions = State(initialValue: store.load())
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Custom Instructions")
                .font(.title2)
                .fontWeight(.semibold)

            Text("Optional guidance for preserving your voice, wording, and style. A linked Markdown file is read fresh for each eligible dictation, replaces the inline fallback while linked, and is sent to your selected Smart Cleanup provider with the transcript.")
                .foregroundStyle(.secondary)

            Text("If you already have a writing-voice skill or style guide, link it here—there is no need to export another one from Vox.")
                .foregroundStyle(.secondary)

            HStack {
                Button("Choose Markdown Style File…") { chooseStyleFile() }
                if let linkedFileName {
                    Text(linkedFileName).foregroundStyle(.secondary)
                    Button("Unlink") {
                        styleSource.clear()
                        self.linkedFileName = nil
                        message = "External style file unlinked."
                    }
                }
            }

            Text("For a Vox-generated skill, about 100 prose dictations produces a rough first pass. For relatively accurate results, aim for roughly 500 prose dictations or 10,000–15,000 attributable words across several audiences and contexts.")
                .font(.caption)
                .foregroundStyle(.secondary)

            TextEditor(text: $instructions)
                .font(.system(.body, design: .monospaced))
                .accessibilityLabel("Custom Instructions")
                .frame(minHeight: 220)
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(Color(NSColor.separatorColor), lineWidth: 1)
                )

            HStack {
                Button("Save") { save() }
                    .keyboardShortcut(.defaultAction)
                Button("Reset") { reset() }
                Button("Reveal in Finder") { revealInFinder() }
                Button("Export Writing-Voice Skill…") { exportWritingStyle() }
                if let message {
                    Text(message)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onAppear {
            instructions = store.load()
            linkedFileName = try? styleSource.linkedURL()?.lastPathComponent
        }
    }

    private func save() {
        do {
            try store.save(instructions)
            message = "Saved."
        } catch {
            message = "Save failed: \(error.localizedDescription)"
        }
    }

    private func reset() {
        do {
            try store.reset()
            instructions = ""
            message = "Reset."
        } catch {
            message = "Reset failed: \(error.localizedDescription)"
        }
    }

    private func revealInFinder() {
        do {
            try store.ensureFileExists()
            NSWorkspace.shared.activateFileViewerSelecting([store.fileURL])
        } catch {
            message = "Reveal failed: \(error.localizedDescription)"
        }
    }

    private func chooseStyleFile() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.allowedContentTypes = [UTType(filenameExtension: "md") ?? .plainText, .plainText]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try styleSource.select(url)
            _ = try styleSource.loadExternal()
            linkedFileName = url.lastPathComponent
            message = "Linked and readable."
        } catch {
            styleSource.clear()
            linkedFileName = nil
            message = "Link failed: \(error.localizedDescription)"
        }
    }

    private func exportWritingStyle() {
        let markdown = WritingStyleExporter.markdown(
            dictations: DictationHistoryStore.shared.list(),
            meetings: MeetingTranscriptStore().list()
        )
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "SKILL.md"
        panel.allowedContentTypes = [UTType(filenameExtension: "md") ?? .plainText]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try markdown.write(to: url, atomically: true, encoding: .utf8)
            message = "Import-ready writing-voice skill exported."
        } catch {
            message = "Export failed: \(error.localizedDescription)"
        }
    }
}

struct DictionaryRow: View {
    let entry: DictionaryEntry
    let onToggle: () -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Toggle("Enable \(entry.spoken)", isOn: Binding(
                get: { entry.enabled },
                set: { _ in onToggle() }
            ))
            .labelsHidden()
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(entry.spoken).font(.system(.body, design: .monospaced))
                    Text("→").foregroundStyle(.secondary)
                    Text(entry.replacement.isEmpty ? "(delete)" : entry.replacement)
                        .font(.system(.body, design: .monospaced))
                }
                HStack(spacing: 8) {
                    Text(entry.mode.rawValue).font(.caption).foregroundStyle(.secondary)
                    if entry.startsWith {
                        Text("start").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            Spacer()
            Button(action: onEdit) {
                Image(systemName: "pencil")
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Edit \(entry.spoken)")
            .help("Edit entry")
            Button(action: onDelete) {
                Image(systemName: "trash")
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Delete \(entry.spoken)")
            .help("Delete entry")
        }
        .padding(.vertical, 2)
    }
}

struct DictionaryEditSheet: View {
    @State var entry: DictionaryEntry
    let isNew: Bool
    let onSave: (DictionaryEntry) -> Void
    let onCancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(isNew ? "Add entry" : "Edit entry").font(.title3).fontWeight(.semibold)

            VStack(alignment: .leading, spacing: 4) {
                Text("Spoken").font(.caption)
                TextField("e.g. vox", text: $entry.spoken)
                    .textFieldStyle(.roundedBorder)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Replacement").font(.caption)
                TextField("e.g. Vox", text: $entry.replacement)
                    .textFieldStyle(.roundedBorder)
            }

            HStack(spacing: 16) {
                Picker("Mode", selection: $entry.mode) {
                    ForEach(Scope.allCases, id: \.self) { s in
                        Text(s.rawValue).tag(s)
                    }
                }
                .frame(maxWidth: 180)

                Toggle("Match only at start", isOn: $entry.startsWith)
                Toggle("Case-insensitive", isOn: $entry.caseInsensitive)
            }

            HStack {
                Spacer()
                Button("Cancel", action: onCancel)
                Button(isNew ? "Add" : "Save") { onSave(entry) }
                    .keyboardShortcut(.defaultAction)
                    .disabled(entry.spoken.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding()
        .frame(width: 460)
    }
}

struct HotkeySettingsView: View {
    @State private var record = AppSettings.recordHotkey
    @State private var mode = AppSettings.modeToggleHotkey
    @State private var meeting = AppSettings.meetingHotkey
    @State private var paste = AppSettings.pasteLastHotkey

    var body: some View {
        let bindings = [("Record dictation", $record), ("Toggle mode", $mode),
                        ("Show or hide meeting panel", $meeting), ("Paste last transcription", $paste)]
        VStack(alignment: .leading, spacing: 8) {
            Text("Hotkeys").font(.headline)
            ForEach(bindings.indices, id: \.self) { index in
                let (label, key) = bindings[index]
                HotkeyRecorderField(hotkey: key, label: label, allowTriggerModePicker: index == 0)
            }
            if let warning = Hotkey.conflictMessage(for: bindings.map { ($0.0, $0.1.wrappedValue) }) {
                Label(warning, systemImage: "exclamationmark.triangle").font(.callout)
            }
            Button("Reset hotkeys to defaults") {
                record = .defaultRecord
                mode = .defaultModeToggle
                meeting = .defaultMeeting
                paste = .defaultPasteLast
            }
            .controlSize(.small)
        }
        .onChange(of: record) { AppSettings.recordHotkey = $0 }
        .onChange(of: mode) { AppSettings.modeToggleHotkey = $0 }
        .onChange(of: meeting) { AppSettings.meetingHotkey = $0 }
        .onChange(of: paste) { AppSettings.pasteLastHotkey = $0 }
    }
}

private struct HotkeyRecorderField: View {
    @Binding var hotkey: Hotkey
    let label: String
    let allowTriggerModePicker: Bool
    @State private var isRecording = false
    @State private var recorder: HotkeyRecorder?
    @State private var hint: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.callout)
            HStack(spacing: 8) {
                Button {
                    startRecording()
                } label: {
                    Text(isRecording ? "Press your shortcut…" : hotkey.displayName)
                        .frame(minWidth: 200, alignment: .leading)
                }
                .buttonStyle(.bordered)
                .accessibilityLabel("Change \(label) shortcut")
                .accessibilityValue(isRecording ? "Listening" : hotkey.displayName)
                .help("Click to set a shortcut. Press Escape to cancel.")

                if allowTriggerModePicker {
                    Picker("Recording trigger", selection: $hotkey.triggerMode) {
                        Text("Press-and-hold").tag(TriggerMode.pressHold)
                        Text("Tap-to-toggle").tag(TriggerMode.tapToggle)
                    }
                    .labelsHidden()
                    .frame(maxWidth: 180)
                }

                Spacer(minLength: 8)
                Button(hotkey.enabled ? "Disable" : "Enable") {
                    hotkey.enabled.toggle()
                }
                .accessibilityLabel("\(hotkey.enabled ? "Disable" : "Enable") \(label)")
            }
            if let h = hint {
                Text(h).font(.caption2).foregroundStyle(.secondary)
            }
        }
    }

    private func startRecording() {
        isRecording = true
        hint = nil
        let r = HotkeyRecorder(existingTriggerMode: hotkey.triggerMode)
        recorder = r
        let started = r.start { [hotkey] result in
            isRecording = false
            recorder = nil
            if let captured = result, captured.isValid {
                self.hotkey = Hotkey(
                    key: captured.key,
                    modifiers: captured.modifiers,
                    triggerMode: hotkey.triggerMode,
                    enabled: true
                )
            } else if result != nil {
                hint = "Combo needs at least one modifier."
            } // nil = cancelled / timeout, leave existing binding
        }
        if !started {
            isRecording = false
            recorder = nil
            hint = "Another hotkey field is already listening."
        }
    }
}

extension Hotkey {
    var displayName: String {
        let name: String
        switch key {
        case .fn: name = "Fn"
        case .modifier(let modifier): name = displayModifiers([modifier])
        case .keycode(let code): name = displayModifiers(modifiers) + keyName(forKeycode: code)
        }
        return enabled ? name : "\(name) (disabled)"
    }

    func recordingHint(ignored: Bool) -> String {
        if ignored { return "The recording shortcut is ignored on this Mac." }
        if !enabled { return "Enable Record dictation in Settings → Hotkeys to get started." }
        switch triggerMode {
        case .pressHold: return "Hold \(displayName) to record, then release to transcribe."
        case .tapToggle: return "Tap \(displayName) to record, then tap again to transcribe."
        }
    }
}

private func displayModifiers(_ mods: Set<Modifier>) -> String {
    var s = ""
    if mods.contains(.control) { s += "⌃" }
    if mods.contains(.option)  { s += "⌥" }
    if mods.contains(.shift)   { s += "⇧" }
    if mods.contains(.command) { s += "⌘" }
    return s
}

private func keyName(forKeycode kc: UInt16) -> String {
    let map: [UInt16: String] = [
        UInt16(kVK_ANSI_A): "A", UInt16(kVK_ANSI_B): "B", UInt16(kVK_ANSI_C): "C",
        UInt16(kVK_ANSI_D): "D", UInt16(kVK_ANSI_E): "E", UInt16(kVK_ANSI_F): "F",
        UInt16(kVK_ANSI_G): "G", UInt16(kVK_ANSI_H): "H", UInt16(kVK_ANSI_I): "I",
        UInt16(kVK_ANSI_J): "J", UInt16(kVK_ANSI_K): "K", UInt16(kVK_ANSI_L): "L",
        UInt16(kVK_ANSI_M): "M", UInt16(kVK_ANSI_N): "N", UInt16(kVK_ANSI_O): "O",
        UInt16(kVK_ANSI_P): "P", UInt16(kVK_ANSI_Q): "Q", UInt16(kVK_ANSI_R): "R",
        UInt16(kVK_ANSI_S): "S", UInt16(kVK_ANSI_T): "T", UInt16(kVK_ANSI_U): "U",
        UInt16(kVK_ANSI_V): "V", UInt16(kVK_ANSI_W): "W", UInt16(kVK_ANSI_X): "X",
        UInt16(kVK_ANSI_Y): "Y", UInt16(kVK_ANSI_Z): "Z",
        UInt16(kVK_ANSI_0): "0", UInt16(kVK_ANSI_1): "1", UInt16(kVK_ANSI_2): "2",
        UInt16(kVK_ANSI_3): "3", UInt16(kVK_ANSI_4): "4", UInt16(kVK_ANSI_5): "5",
        UInt16(kVK_ANSI_6): "6", UInt16(kVK_ANSI_7): "7", UInt16(kVK_ANSI_8): "8",
        UInt16(kVK_ANSI_9): "9",
        UInt16(kVK_Space): "Space", UInt16(kVK_Return): "Return",
        UInt16(kVK_Tab): "Tab", UInt16(kVK_Escape): "Esc",
    ]
    return map[kc] ?? "key(\(kc))"
}
