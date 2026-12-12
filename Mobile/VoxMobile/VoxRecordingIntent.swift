import ActivityKit
import AppIntents
import Foundation
import VoxCore

struct VoxRecordingAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var isRecording: Bool
    }

    var startedAt: Date
}

@available(iOS 18.0, *)
struct ToggleVoxRecordingIntent: AudioRecordingIntent, LiveActivityIntent {
    static let title: LocalizedStringResource = "Toggle Vox Dictation"
    static let description = IntentDescription("Start or stop Vox dictation without leaving the current app.")

    @available(iOS 26.0, *)
    static var supportedModes: IntentModes { .background }

    @available(iOS 27.0, *)
    static var allowedExecutionTargets: IntentExecutionTargets { .main }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let message = try await MobileDictationCoordinator.shared.toggleIntent()
        return .result(dialog: IntentDialog(stringLiteral: message))
    }
}

@available(iOS 18.0, *)
struct VoxAppShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: ToggleVoxRecordingIntent(),
            phrases: ["Toggle dictation with \(.applicationName)"],
            shortTitle: "Toggle Dictation",
            systemImageName: "mic.fill"
        )
    }
}

// The keyboard and the App Intent share one recorder and cancellation loop.
// An intent still skips cleanup, dictionary processing and host history.
@MainActor
final class IntentRecordingActivity {
    private let activity: Activity<VoxRecordingAttributes>

    init() throws {
        activity = try Activity.request(
            attributes: VoxRecordingAttributes(startedAt: Date()),
            content: ActivityContent(state: .init(isRecording: true), staleDate: nil)
        )
    }

    func end() {
        Task { [activity] in
            await activity.end(
                ActivityContent(state: .init(isRecording: false), staleDate: nil),
                dismissalPolicy: .immediate
            )
        }
    }
}
