import AppKit

@main
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let menuController = MenuBarController()
    private var meetingRecovery: MeetingRecoveryScheduler?

    static func main() {
        URLCache.disableShared()
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        // `.accessory` keeps Vox out of the Dock — it's primarily a menu-bar
        // app. Settings and the meeting panel manage their own window levels.
        app.setActivationPolicy(.accessory)
        app.mainMenu = makeMainMenu()
        app.run()
    }

    /// Vox shows no menu bar, but macOS resolves ⌘C, ⌘V and the other editing
    /// shortcuts in its windows through the main menu.
    static func makeMainMenu() -> NSMenu {
        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        edit.addItem(.separator())
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        let main = NSMenu()
        main.addItem(withTitle: "Edit", action: nil, keyEquivalent: "").submenu = edit
        return main
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        Relocator.offerMoveToApplicationsIfNeeded()
        AutoRelaunch.installAndHandOffIfNeeded()
        let transcriptStore = MeetingTranscriptStore()
        transcriptStore.recoverInFlightSessions()
        DictationHistoryStore.shared.pruneExpired(retention: AppSettings.dictationHistoryRetention)
        let dictDeleted = RecordingArchive.removeLeftoverRecordings()
        Task.detached(priority: .utility) { transcriptStore.applyAudioRetention() }
        if dictDeleted > 0 { dlog("privacy audio sweep: dictation=\(dictDeleted)") }
        for name in [Notification.Name.NSCalendarDayChanged, NSApplication.didBecomeActiveNotification] {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { _ in
                DictationHistoryStore.shared.pruneExpired(retention: AppSettings.dictationHistoryRetention)
                Task.detached(priority: .utility) { MeetingTranscriptStore().applyAudioRetention() }
            }
        }
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { _ in
            DictationHistoryStore.shared.pruneExpired(retention: AppSettings.dictationHistoryRetention)
            Task.detached(priority: .utility) { MeetingTranscriptStore().applyAudioRetention() }
        }
        let recovery = MeetingRecoveryScheduler(session: .shared, store: transcriptStore)
        meetingRecovery = recovery
        recovery.start()
        NotificationCenter.default.addObserver(forName: .meetingTranscriptStoreDidChange, object: nil, queue: .main) { [weak recovery] _ in
            Task { @MainActor in recovery?.requestSweep() }
        }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak recovery] _ in
            Task { @MainActor in recovery?.requestSweep() }
        }
        menuController.start()
        try? CleanupProfileStore.shared.ensureFileExists()
        DictionaryStore.shared.load()
        DictionaryStore.shared.startWatching()
        Task { @MainActor in
            MainWindowController.shared.showHome(source: .launch)
        }
        NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { _ in
            // Cheap belt-and-suspenders: reload on focus in case the watcher
            // missed an event or never started.
            Task { @MainActor in
                DictionaryStore.shared.load()
            }
        }
    }
}
