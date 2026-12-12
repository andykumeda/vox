import Combine
import Foundation
import UIKit
import VoxCore

@MainActor
final class MobileDictationCoordinator: ObservableObject {
    static let shared = MobileDictationCoordinator()

    @Published private(set) var phase: MobileDictationPhase = .idle
    @Published private(set) var statusMessage = "Ready"
    @Published private(set) var activeRequestID: UUID?

    let settings: MobileSettings
    let history: MobileHistoryStore
    let dictionary: DictionaryStore

    private let recorder = MobileAudioRecorder()
    private let exchangeStore: MobileDictationExchangeStore?
    private var pollTimer: Timer?
    private var backgroundTaskID: UIBackgroundTaskIdentifier = .invalid
    private var transcriptionTask: Task<Void, Never>?
    private var intentActivity: IntentRecordingActivity?

    private init() {
        settings = MobileSettings()
        history = MobileHistoryStore()
        let dictionaryURL = try? MobileAppGroup.dictionaryURL()
        dictionary = DictionaryStore(
            fileURL: dictionaryURL ?? DictionaryStore.defaultFileURL(),
            bundledDefaults: []
        )
        exchangeStore = try? MobileAppGroup.exchangeStore()
        dictionary.load()
        refreshExchangeState()
        startPolling()
        resumePendingRequestIfNeeded()
    }

    deinit {
        pollTimer?.invalidate()
    }

    func handle(url: URL) {
        guard url.scheme == "vox",
              url.host == "dictate",
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let requestValue = components.queryItems?.first(where: { $0.name == "id" })?.value,
              let requestID = UUID(uuidString: requestValue)
        else {
            statusMessage = "The dictation link was invalid."
            return
        }
        Task { try? await startRecording(requestID: requestID) }
    }

    func startTestDictation() {
        guard let exchangeStore else {
            statusMessage = "The shared keyboard container is unavailable."
            return
        }
        do {
            let exchange = try exchangeStore.beginRequest()
            guard let requestID = exchange.requestID else { return }
            Task { try? await startRecording(requestID: requestID) }
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    func toggleIntent() async throws -> String {
        guard let exchangeStore else { throw MobileAppGroupError.containerUnavailable }
        if let requestID = activeRequestID, intentActivity != nil, recorder.isRecording {
            requestStop(requestID: requestID)
            guard let task = transcriptionTask else { throw MobileRecorderError.couldNotStart }
            await task.value
            return statusMessage
        }
        // Never replace another recording or an unconsumed result.
        let requestID = UUID()
        try exchangeStore.beginRequest(requestID: requestID)
        UserDefaults(suiteName: MobileAppGroup.identifier)?
            .set(requestID.uuidString, forKey: "keyboard.activeRequestID")
        try await startRecording(requestID: requestID, fromIntent: true)
        return "Vox is recording."
    }

    func stopRecording() {
        guard let requestID = activeRequestID else { return }
        requestStop(requestID: requestID)
    }

    func cancel() {
        guard let requestID = activeRequestID else { return }
        abandonRequest()
        do {
            try exchangeStore?.transition(requestID: requestID, to: .cancelled)
            refreshExchangeState()
        } catch {
            statusMessage = "Recording stopped. Could not update keyboard state."
        }
    }

    private func abandonRequest() {
        transcriptionTask?.cancel()
        transcriptionTask = nil
        recorder.cancel()
        intentActivity?.end()
        intentActivity = nil
        finishBackgroundTask()
        activeRequestID = nil
    }

    func resetExchangeState() {
        abandonRequest()
        guard let exchangeStore else { return }
        do {
            try exchangeStore.reset()
            refreshExchangeState()
        } catch {
            statusMessage = "Could not reset dictation state."
        }
    }

    private func startRecording(requestID: UUID, fromIntent: Bool = false) async throws {
        guard let exchangeStore else { throw MobileAppGroupError.containerUnavailable }
        let exchange = try exchangeStore.load()
        guard exchange.requestID == requestID, exchange.phase == .requestingHandoff else {
            throw MobileDictationExchangeError.requestMismatch
        }
        guard activeRequestID != requestID else { return }
        if activeRequestID != nil { abandonRequest() }
        activeRequestID = requestID
        beginBackgroundTask(requestID: requestID)
        do {
            if fromIntent { intentActivity = try IntentRecordingActivity() }
            _ = try await recorder.start(requestID: requestID) {
                let latest = try exchangeStore.load()
                return self.activeRequestID == requestID && latest.requestID == requestID
                    && latest.phase == .requestingHandoff
            }
            guard activeRequestID == requestID else { throw CancellationError() }
            try exchangeStore.transition(requestID: requestID, to: .recording)
            phase = .recording
            statusMessage = "Recording — swipe back to your app, then tap Stop in the Vox keyboard."
        } catch {
            if activeRequestID == requestID {
                abandonRequest()
                _ = try? exchangeStore.transition(
                    requestID: requestID, to: .failed, errorMessage: error.localizedDescription
                )
                refreshExchangeState()
            }
            throw error
        }
    }

    private func requestStop(requestID: UUID) {
        guard let exchangeStore, activeRequestID == requestID, transcriptionTask == nil else { return }
        do {
            let current = try exchangeStore.load()
            guard current.requestID == requestID else { throw MobileDictationExchangeError.requestMismatch }
            if current.phase == .recording {
                try exchangeStore.transition(requestID: requestID, to: .stopRequested)
            }
            guard let recordingURL = recorder.stop() else { throw MobileRecorderError.couldNotStart }
            try exchangeStore.transition(requestID: requestID, to: .transcribing)
            let fromIntent = intentActivity != nil
            intentActivity?.end()
            intentActivity = nil
            phase = .transcribing
            statusMessage = "Transcribing…"
            transcriptionTask = Task {
                await transcribe(requestID: requestID, recordingURL: recordingURL, fromIntent: fromIntent)
            }
        } catch {
            abandonRequest()
            _ = try? exchangeStore.transition(
                requestID: requestID, to: .failed, errorMessage: error.localizedDescription
            )
            refreshExchangeState()
        }
    }

    private func transcribe(requestID: UUID, recordingURL: URL, fromIntent: Bool) async {
        defer {
            try? FileManager.default.removeItem(at: recordingURL)
            if activeRequestID == requestID {
                transcriptionTask = nil
                finishBackgroundTask()
                activeRequestID = nil
                refreshExchangeState()
            }
        }
        guard let exchangeStore, activeRequestID == requestID, !Task.isCancelled else { return }
        var capturedMetrics: WAVAudioMetrics?
        do {
            let current = try exchangeStore.load()
            guard current.requestID == requestID, current.phase == .transcribing else { return }
            let wav = try Data(contentsOf: recordingURL)
            guard let metrics = WAVAudioMetrics.analyze(wav) else {
                throw DictationPipelineError.invalidAudio
            }
            capturedMetrics = metrics
            let provider = try settings.validatedDictationProvider()
            guard let apiKey = settings.readAPIKey(provider: provider)?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !apiKey.isEmpty
            else {
                throw TranscriptionError.missingAPIKey
            }

            let transcriber = OpenAITranscriber(
                provider: provider,
                modelProvider: { ServiceConfiguration.value(provider == .openrouter ? .openrouterDictationModel : .openaiDictationModel) },
                apiKeyProvider: { apiKey }
            )
            let cleanupEnabled = !fromIntent && settings.smartCleanupEnabled
            let cleaner: CleanupProcessor.LLMCleanFunc?
            if cleanupEnabled {
                let cleanupProvider = try settings.validatedCleanupProvider()
                let cleanupKey = settings.readAPIKey(provider: cleanupProvider)
                // Apply replacements locally. Never append the complete dictionary
                // to a mobile cleanup request.
                cleaner = makeLiveLLMCleaner(
                    apiKeyProvider: { cleanupKey },
                    configurationProvider: { try .resolve(provider: cleanupProvider) }
                )
            } else {
                cleaner = nil
            }
            let pipeline = DictationPipeline(
                transcribe: { wav, mode in
                    try await transcriber.transcribe(wav: wav, mode: mode)
                },
                llmCleaner: cleaner
            )
            let result = try await pipeline.transcribe(
                recording: DictationRecording(wav: wav, metrics: metrics),
                configuration: DictationConfiguration(
                    mode: .prose,
                    smartCleanupEnabled: cleanupEnabled,
                    dictionaryEntries: fromIntent ? [] : dictionary.entries
                )
            )
            try Task.checkCancellation()
            guard activeRequestID == requestID else { return }
            // Commit the matching exchange before history. A cancellation or
            // replacement that won the race must not leave a transcript behind.
            try exchangeStore.transition(requestID: requestID, to: .ready, resultText: result.text)
            if !fromIntent {
                history.record(text: result.text, rawText: result.rawText, durationSec: metrics.durationSec)
            }
            phase = .ready
            statusMessage = "Done — the Vox keyboard will insert your text."
        } catch where Task.isCancelled || activeRequestID != requestID {
            return
        } catch DictationPipelineError.noSpeech {
            let diagnostic: String
            if let metrics = capturedMetrics {
                diagnostic = String(
                    format: "No speech detected (%.1fs, RMS %.0f, voiced %.2fs).",
                    metrics.durationSec,
                    metrics.rms,
                    metrics.voicedDurationSec
                )
            } else {
                diagnostic = "We didn’t catch any speech. Please try again."
            }
            _ = try? exchangeStore.transition(
                requestID: requestID,
                to: .failed,
                errorMessage: diagnostic
            )
            statusMessage = diagnostic
        } catch DictationPipelineError.suspectedHallucination {
            _ = try? exchangeStore.transition(
                requestID: requestID,
                to: .failed,
                errorMessage: "The transcription looked unreliable, so Vox did not insert it."
            )
        } catch {
            _ = try? exchangeStore.transition(
                requestID: requestID,
                to: .failed,
                errorMessage: error.localizedDescription
            )
        }
    }

    private func startPolling() {
        pollTimer = Timer.scheduledTimer(withTimeInterval: 0.20, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                self.refreshExchangeState()
            }
        }
        if let pollTimer {
            RunLoop.main.add(pollTimer, forMode: .common)
        }
    }

    /// If the keyboard could not foreground Vox, resume its pending request
    /// when the user opens Vox manually.
    func resumePendingRequestIfNeeded() {
        guard let exchangeStore,
              let exchange = try? exchangeStore.load(),
              exchange.phase == .requestingHandoff,
              let requestID = exchange.requestID
        else { return }
        Task { try? await startRecording(requestID: requestID) }
    }

    private func refreshExchangeState() {
        guard let exchangeStore, let exchange = try? exchangeStore.load() else {
            if activeRequestID != nil {
                abandonRequest()
                statusMessage = "Recording stopped. Keyboard state is unavailable."
            }
            return
        }
        if let requestID = activeRequestID {
            switch exchange.action(for: requestID) {
            case .cancel: abandonRequest()
            case .stop:
                requestStop(requestID: requestID)
                return
            case .wait: break
            }
        }
        phase = exchange.phase
        switch exchange.phase {
        case .idle: statusMessage = "Ready"
        case .requestingHandoff: statusMessage = "Opening Vox to start the microphone…"
        case .recording: statusMessage = "Recording…"
        case .stopRequested: statusMessage = "Stopping…"
        case .transcribing: statusMessage = "Transcribing…"
        case .ready: statusMessage = "Ready to insert from the Vox keyboard."
        case .consumed: statusMessage = "Inserted"
        case .cancelled: statusMessage = "Cancelled"
        case .failed: statusMessage = exchange.errorMessage ?? "Dictation failed."
        }
    }

    private func beginBackgroundTask(requestID: UUID) {
        finishBackgroundTask()
        backgroundTaskID = UIApplication.shared.beginBackgroundTask(withName: "Vox dictation") { [weak self] in
            Task { @MainActor [weak self] in
                guard self?.activeRequestID == requestID else { return }
                self?.cancel()
            }
        }
    }

    private func finishBackgroundTask() {
        guard backgroundTaskID != .invalid else { return }
        UIApplication.shared.endBackgroundTask(backgroundTaskID)
        backgroundTaskID = .invalid
    }
}
