import Foundation

enum TranscriptionModel: CaseIterable, Hashable, Sendable {
    case mini, full, whisper
    static let defaultModel: TranscriptionModel = .full
    private var configurationKey: ServiceConfiguration.Key {
        switch self {
        case .mini: return .miniDictationModel
        case .full: return .openaiDictationModel
        case .whisper: return .whisperDictationModel
        }
    }
    var preferenceValue: String {
        switch self { case .mini: return "mini"; case .full: return "full"; case .whisper: return "whisper" }
    }
    var rawValue: String { ServiceConfiguration.value(configurationKey) }
    init?(rawValue: String) {
        guard let match = Self.allCases.first(where: {
            $0.preferenceValue == rawValue || $0.rawValue == rawValue || ServiceConfiguration.defaultValue($0.configurationKey) == rawValue
        }) else { return nil }
        self = match
    }
    var displayName: String { rawValue }

    // USD per minute of audio. Output text tokens cost extra but are
    // negligible (<100 tokens/transcription). Update if OpenAI pricing changes.
    var usdPerMinute: Double {
        switch self {
        case .mini: return ServiceConfiguration.estimate(.miniUSDPerMinute)
        case .full: return ServiceConfiguration.estimate(.fullUSDPerMinute)
        case .whisper: return ServiceConfiguration.estimate(.whisperUSDPerMinute)
        }
    }
}

public enum MeetingProvider: String, CaseIterable, Sendable {
    case deepgram
    case openai
    case openrouter

    public var displayName: String {
        switch self {
        case .deepgram: return "Deepgram (diarized speakers)"
        case .openai:   return "OpenAI (Microphone/Other only)"
        case .openrouter: return "OpenRouter (Microphone/Other; optional diarization)"
        }
    }

    // Each captured stream can add billable audio time at the configured rate.
    public var usdPerHour: Double {
        switch self {
        case .deepgram: return ServiceConfiguration.estimate(.deepgramUSDPerHour)
        case .openai:   return ServiceConfiguration.estimate(.meetingUSDPerHour)
        case .openrouter: return ServiceConfiguration.estimate(.openrouterMeetingUSDPerHour)
        }
    }
}

public enum DictationHistoryRetention: String, CaseIterable, Sendable {
    case forever
    case year
    case ninetyDays
    case thirtyDays

    public var displayName: String {
        switch self {
        case .forever:    return "Forever"
        case .year:       return "1 year"
        case .ninetyDays: return "90 days"
        case .thirtyDays: return "30 days"
        }
    }
}

public enum ModeOverride: String, CaseIterable, Sendable {
    case auto      // ContextDetector decides (terminal apps → command, others → prose)
    case prose     // always prose
    case chat      // prose formatting, delivered to the AI chat window

    public var displayName: String {
        switch self {
        case .auto:    return "Auto (detect by app)"
        case .prose:   return "Always prose"
        case .chat:    return "AI chat"
        }
    }
}

enum MeetingRecordingRetentionDays: Int, CaseIterable, Sendable {
    case seven = 7, thirty = 30, ninety = 90
    static let defaultValue: Self = .thirty
    var displayName: String { "\(rawValue) days" }
}

struct MeetingRecordingRetention: Equatable, Sendable {
    var enabled: Bool
    var days: MeetingRecordingRetentionDays

    func expiry(for session: TranscriptSession) -> Date {
        (session.endedAt ?? session.startedAt).addingTimeInterval(Double(days.rawValue) * 24 * 60 * 60)
    }
}

enum AppSettings {
    static var retainMeetingRecordings: Bool {
        get { UserDefaults.standard.bool(forKey: "retainMeetingRecordings") }
        set { UserDefaults.standard.set(newValue, forKey: "retainMeetingRecordings") }
    }

    static var meetingRecordingRetentionDays: MeetingRecordingRetentionDays {
        get {
            MeetingRecordingRetentionDays(rawValue: UserDefaults.standard.integer(forKey: "meetingRecordingRetentionDays"))
                ?? .defaultValue
        }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: "meetingRecordingRetentionDays") }
    }

    static var meetingRecordingRetention: MeetingRecordingRetention {
        MeetingRecordingRetention(enabled: retainMeetingRecordings, days: meetingRecordingRetentionDays)
    }

    private static let audioInputDeviceUIDKey = "audioInputDeviceUID"
    private static let keepKey = "keepTranscriptionOnClipboard"
    private static let remoteControlModeKey = "remoteControlModeEnabled"
    private static let ignoreRecordHotkeyKey = "ignoreRecordHotkey"
    private static let modelKey = "transcriptionModel"
    private static let forceProseKey = "forceProseMode"   // legacy — read for migration only
    private static let modeOverrideKey = "modeOverride"
    private static let modeBeforeChatKey = "modeBeforeChat"
    private static let smartCleanupKey = "smartCleanupEnabled"
    private static let meetingModeKey = "meetingModeEnabled"
    private static let meetingConsentKey = "meetingConsentAcknowledged"
    private static let autoShowMeetingPanelKey = "autoShowMeetingPanel"
    private static let meetingSummaryEnabledKey = "meetingSummaryEnabled"
    private static let meetingProviderKey = "meetingProvider"

    /// A persistent Core Audio device UID. Nil follows the macOS default input;
    /// a non-nil value is explicitly bound before every recording.
    static var audioInputDeviceUID: String? {
        get {
            guard let uid = UserDefaults.standard.string(forKey: audioInputDeviceUIDKey),
                  !uid.isEmpty
            else { return nil }
            return uid
        }
        set {
            if let newValue, !newValue.isEmpty {
                UserDefaults.standard.set(newValue, forKey: audioInputDeviceUIDKey)
            } else {
                UserDefaults.standard.removeObject(forKey: audioInputDeviceUIDKey)
            }
        }
    }

    // Defaults to true. Restoring the prior clipboard ~1.5s after ⌘V races
    // web text inputs (Comet/Perplexity sidebar, Slack web, etc.) that read
    // the pasteboard asynchronously after the paste event — the restore lands
    // first and the app reads the prior clipboard contents instead of the
    // transcript. Keeping the transcript on the clipboard sidesteps the race;
    // users who want auto-restore can opt out in Settings.
    static var keepTranscriptionOnClipboard: Bool {
        get {
            if let stored = UserDefaults.standard.object(forKey: keepKey) as? Bool {
                return stored
            }
            return true
        }
        set { UserDefaults.standard.set(newValue, forKey: keepKey) }
    }

    static var remoteControlModeEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: remoteControlModeKey) }
        set { UserDefaults.standard.set(newValue, forKey: remoteControlModeKey) }
    }

    static var ignoreRecordHotkey: Bool {
        get { UserDefaults.standard.bool(forKey: ignoreRecordHotkeyKey) }
        set { UserDefaults.standard.set(newValue, forKey: ignoreRecordHotkeyKey) }
    }

    static var dictationProvider: DictationProvider {
        get {
            (try? resolvedDictationProvider()) ?? .openai
        }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: "dictationProvider") }
    }

    /// Absent overrides follow dictation, including installations that selected
    /// OpenRouter before independent text-provider controls existed.
    static func resolvedDictationProvider() throws -> DictationProvider {
        DictationProvider(rawValue: try ServiceConfiguration.string(.dictationProvider))!
    }
    static var cleanupProvider: DictationProvider { (try? resolvedTextProvider(.cleanupProvider)) ?? dictationProvider }
    static var summaryProvider: DictationProvider { (try? resolvedTextProvider(.summaryProvider)) ?? dictationProvider }
    static func resolvedTextProvider(_ key: ServiceConfiguration.Key) throws -> DictationProvider {
        let value = try ServiceConfiguration.string(key)
        return value == "followDictation" ? try resolvedDictationProvider() : DictationProvider(rawValue: value)!
    }

    static var dictationModel: String {
        if dictationProvider == .openrouter { return ServiceConfiguration.value(.openrouterDictationModel) }
        return transcriptionModel.rawValue
    }

    static var effectiveTranscriptionModel: TranscriptionModel {
        dictationProvider == .openrouter ? .full : transcriptionModel
    }

    static var transcriptionModel: TranscriptionModel {
        get {
            if let raw = UserDefaults.standard.string(forKey: modelKey),
               let m = TranscriptionModel(rawValue: raw) {
                return m
            }
            return TranscriptionModel.defaultModel
        }
        set { UserDefaults.standard.set(newValue.preferenceValue, forKey: modelKey) }
    }

    static var modeOverride: ModeOverride {
        get {
            // Read new key first; fall back to legacy forceProseMode bool for migration.
            if let raw = UserDefaults.standard.string(forKey: modeOverrideKey),
               let m = ModeOverride(rawValue: raw) {
                return m
            }
            // Legacy migration: forceProseMode=true → .prose; absent or false → .auto.
            // A saved "command" override (removed in 0.8.0) lands here too: chat
            // sends text to a model, so it is never selected on the user's behalf.
            if UserDefaults.standard.bool(forKey: forceProseKey) {
                return .prose
            }
            return .auto
        }
        set {
            let current = modeOverride
            if newValue == .chat, current != .chat {
                UserDefaults.standard.set(current.rawValue, forKey: modeBeforeChatKey)
            }
            UserDefaults.standard.set(newValue.rawValue, forKey: modeOverrideKey)
        }
    }

    /// The mode the toggle shortcut returns to when it leaves AI chat.
    static var modeBeforeChat: ModeOverride {
        UserDefaults.standard.string(forKey: modeBeforeChatKey).flatMap(ModeOverride.init) ?? .auto
    }

    static var smartCleanupEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: smartCleanupKey) }
        set { UserDefaults.standard.set(newValue, forKey: smartCleanupKey) }
    }

    static var meetingModeEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: meetingModeKey) }
        set { UserDefaults.standard.set(newValue, forKey: meetingModeKey) }
    }

    static var meetingConsentAcknowledged: Bool {
        get { UserDefaults.standard.bool(forKey: meetingConsentKey) }
        set { UserDefaults.standard.set(newValue, forKey: meetingConsentKey) }
    }

    /// Auto-show the floating Meeting panel when a known meeting app
    /// (Teams, Zoom, Meet, Webex, Slack huddle, etc.) starts a call.
    /// Default OFF — user opts in. Recording is never auto-started.
    static var autoShowMeetingPanel: Bool {
        get { UserDefaults.standard.bool(forKey: autoShowMeetingPanelKey) }
        set {
            UserDefaults.standard.set(newValue, forKey: autoShowMeetingPanelKey)
            NotificationCenter.default.post(name: .autoShowMeetingPanelChanged, object: nil)
        }
    }

    /// Selects the STT provider for meeting transcription.
    /// Smart default: Deepgram if a key is configured, else OpenAI. Once the
    /// user picks explicitly, the choice is honored on subsequent reads.
    static var meetingProvider: MeetingProvider {
        get { (try? resolvedMeetingProvider()) ?? .openai }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: meetingProviderKey) }
    }
    static func resolvedMeetingProvider() throws -> MeetingProvider {
        let value = try ServiceConfiguration.string(.meetingProvider)
        if let provider = MeetingProvider(rawValue: value) { return provider }
        // The documented automatic policy selects from configured credentials
        // before capture; runtime failures never cause a provider switch.
        let hasDeepgram = (KeychainStore(account: "deepgram-api-key").read()?
            .trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false)
        return hasDeepgram ? .deepgram : .openai
    }

    /// Generate a configured text-model summary of each completed meeting. Default ON.
    static var meetingSummaryEnabled: Bool {
        get {
            // Default to true on first read so users get summaries by default.
            if UserDefaults.standard.object(forKey: meetingSummaryEnabledKey) == nil {
                return true
            }
            return UserDefaults.standard.bool(forKey: meetingSummaryEnabledKey)
        }
        set { UserDefaults.standard.set(newValue, forKey: meetingSummaryEnabledKey) }
    }

    private static let dictationHistoryRetentionKey = "dictationHistoryRetention"

    static var dictationHistoryRetention: DictationHistoryRetention {
        get {
            let raw = UserDefaults.standard.string(forKey: dictationHistoryRetentionKey)
            return raw.flatMap(DictationHistoryRetention.init(rawValue:)) ?? .forever
        }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: dictationHistoryRetentionKey) }
    }

    private static let startSoundKey = "startSound"
    private static let stopSoundKey = "stopSound"
    private static let errorSoundKey = "errorSound"

    static var startSound: SystemAlertSound {
        get { readSound(forKey: startSoundKey) ?? .startDefault }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: startSoundKey) }
    }

    static var stopSound: SystemAlertSound {
        get { readSound(forKey: stopSoundKey) ?? .stopDefault }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: stopSoundKey) }
    }

    static var errorSound: SystemAlertSound {
        get { readSound(forKey: errorSoundKey) ?? .errorDefault }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: errorSoundKey) }
    }

    static func sound(for cue: SoundCue) -> SystemAlertSound {
        switch cue {
        case .start: return startSound
        case .stop: return stopSound
        case .error: return errorSound
        }
    }

    private static func readSound(forKey key: String) -> SystemAlertSound? {
        guard let raw = UserDefaults.standard.string(forKey: key) else { return nil }
        return SystemAlertSound(rawValue: raw)
    }

    private static let recordHotkeyKey = "recordHotkey"
    private static let modeToggleHotkeyKey = "modeToggleHotkey"
    private static let meetingHotkeyKey = "meetingHotkey"
    private static let pasteLastHotkeyKey = "pasteLastHotkey"

    static var recordHotkey: Hotkey {
        get { readHotkey(forKey: recordHotkeyKey) ?? .defaultRecord }
        set {
            writeHotkey(newValue, forKey: recordHotkeyKey)
            NotificationCenter.default.post(name: .recordHotkeyChanged, object: nil)
        }
    }

    static var modeToggleHotkey: Hotkey {
        get { readHotkey(forKey: modeToggleHotkeyKey) ?? .defaultModeToggle }
        set {
            writeHotkey(newValue, forKey: modeToggleHotkeyKey)
            NotificationCenter.default.post(name: .modeToggleHotkeyChanged, object: nil)
        }
    }

    static var meetingHotkey: Hotkey {
        get { readHotkey(forKey: meetingHotkeyKey) ?? .defaultMeeting }
        set {
            writeHotkey(newValue, forKey: meetingHotkeyKey)
            NotificationCenter.default.post(name: .meetingHotkeyChanged, object: nil)
        }
    }

    static var pasteLastHotkey: Hotkey {
        get { readHotkey(forKey: pasteLastHotkeyKey) ?? .defaultPasteLast }
        set {
            writeHotkey(newValue, forKey: pasteLastHotkeyKey)
            NotificationCenter.default.post(name: .pasteLastHotkeyChanged, object: nil)
        }
    }

    private static func readHotkey(forKey key: String) -> Hotkey? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(Hotkey.self, from: data)
    }

    private static func writeHotkey(_ h: Hotkey, forKey key: String) {
        if let data = try? JSONEncoder().encode(h) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}

extension Notification.Name {
    static let recordHotkeyChanged = Notification.Name("vox.recordHotkeyChanged")
    static let modeToggleHotkeyChanged = Notification.Name("vox.modeToggleHotkeyChanged")
    static let meetingModeChanged = Notification.Name("vox.meetingModeChanged")
    static let meetingHotkeyChanged = Notification.Name("vox.meetingHotkeyChanged")
    static let pasteLastHotkeyChanged = Notification.Name("vox.pasteLastHotkeyChanged")
    static let autoShowMeetingPanelChanged = Notification.Name("vox.autoShowMeetingPanelChanged")
}
