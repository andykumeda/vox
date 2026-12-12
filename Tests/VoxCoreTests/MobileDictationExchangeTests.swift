import Foundation
import XCTest
@testable import VoxCore

final class MobileDictationExchangeTests: XCTestCase {

    func testCleanupChecksKeyboardCancellationBeforeHostPoll() throws {
        let id = UUID()
        try store.beginRequest(requestID: id)
        for phase in [MobileDictationPhase.recording, .stopRequested, .transcribing] {
            try store.transition(requestID: id, to: phase)
        }
        try store.requireTranscribing(requestID: id)
        try store.transition(requestID: id, to: .cancelled)
        XCTAssertThrowsError(try store.requireTranscribing(requestID: id)) {
            XCTAssertTrue($0 is CancellationError)
        }
        let next = UUID()
        try store.beginRequest(requestID: next)
        for phase in [MobileDictationPhase.recording, .stopRequested, .transcribing] {
            try store.transition(requestID: next, to: phase)
        }
        XCTAssertThrowsError(try store.requireTranscribing(requestID: id))
        try store.requireTranscribing(requestID: next)
    }

    func testInterruptedPollRetriesOnlyTheAbandonedRequest() throws {
        let id = UUID()
        try store.beginRequest(requestID: id)
        try store.transition(requestID: id, to: .recording)
        let saved = try Data(contentsOf: store.fileURL)
        try Data("unreadable".utf8).write(to: store.fileURL)
        XCTAssertThrowsError(try store.reconcileInterruption(requestID: id))
        try saved.write(to: store.fileURL)
        XCTAssertEqual(try store.reconcileInterruption(requestID: id).phase, .failed)
        XCTAssertEqual(try store.load().phase, .failed)
        let next = try store.beginRequest()
        XCTAssertEqual(try store.reconcileInterruption(requestID: id), try store.load())
        XCTAssertEqual(try store.load().requestID, next.requestID)
        XCTAssertEqual(try store.load().phase, .requestingHandoff)
    }

    func testInterruptedPollPreservesCancellationAndReadyText() throws {
        let id = UUID()
        try store.beginRequest(requestID: id)
        for phase in [MobileDictationPhase.recording, .stopRequested, .transcribing] {
            try store.transition(requestID: id, to: phase)
        }
        try store.transition(requestID: id, to: .ready, resultText: "Hello")
        XCTAssertEqual(try store.reconcileInterruption(requestID: id).resultText, "Hello")
        try store.transition(requestID: id, to: .cancelled)
        XCTAssertEqual(try store.reconcileInterruption(requestID: id).phase, .cancelled)
    }

    func testCancellationAndReplacementStopOnlyTheOriginalRecorder() throws {
        let id = UUID()
        try store.beginRequest(requestID: id)
        try store.transition(requestID: id, to: .recording)
        XCTAssertEqual(try store.load().action(for: id), .wait)
        try store.transition(requestID: id, to: .stopRequested)
        XCTAssertEqual(try store.load().action(for: id), .stop)
        try store.transition(requestID: id, to: .transcribing)
        try store.transition(requestID: id, to: .cancelled)
        XCTAssertEqual(try store.load().action(for: id), .cancel)
        XCTAssertThrowsError(try store.transition(requestID: id, to: .ready, resultText: "Too late"))
        let replacement = UUID()
        try store.beginRequest(requestID: replacement)
        XCTAssertEqual(try store.load().action(for: id), .cancel)
        XCTAssertEqual(try store.load().action(for: replacement), .wait)
        XCTAssertThrowsError(try store.reset(matching: id))
        XCTAssertThrowsError(try store.reset(matching: nil))
        XCTAssertEqual(try store.load().requestID, replacement)
        try store.reset(matching: replacement)
        XCTAssertEqual(try store.load().action(for: replacement), .cancel)
    }

    func testResetOfUnreadableExchangeCannotEraseARecoveredResult() throws {
        let id = UUID()
        try store.beginRequest(requestID: id)
        for phase in [MobileDictationPhase.recording, .stopRequested, .transcribing] {
            try store.transition(requestID: id, to: phase)
        }
        try store.transition(requestID: id, to: .ready, resultText: "Ready")
        let saved = try Data(contentsOf: store.fileURL)
        try Data("invalid".utf8).write(to: store.fileURL)
        XCTAssertThrowsError(try store.reset(matching: id))
        try store.reset(matching: nil)
        XCTAssertEqual(try store.load().phase, .idle)
        try saved.write(to: store.fileURL)
        XCTAssertThrowsError(try store.reset(matching: nil))
        XCTAssertEqual(try store.consumeReadyResult(requestID: id), "Ready")
    }

    func testActiveRequestCannotBeReplaced() throws {
        let first = try store.beginRequest()

        XCTAssertThrowsError(try store.beginRequest()) { error in
            XCTAssertEqual(error as? MobileDictationExchangeError, .requestInProgress)
        }

        _ = try store.transition(requestID: try XCTUnwrap(first.requestID), to: .cancelled)
        XCTAssertNoThrow(try store.beginRequest())
    }

    private var temporaryDirectory: URL!
    private var store: MobileDictationExchangeStore!

    override func setUpWithError() throws {
        temporaryDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        store = MobileDictationExchangeStore(
            fileURL: temporaryDirectory.appendingPathComponent("exchange.json")
        )
    }

    override func tearDownWithError() throws {
        if let temporaryDirectory {
            try? FileManager.default.removeItem(at: temporaryDirectory)
        }
    }

    func testRequestCanProgressToOneConsumableResult() throws {
        let requestID = UUID()
        let started = try store.beginRequest(
            now: Date(timeIntervalSince1970: 10),
            requestID: requestID
        )
        XCTAssertEqual(started.phase, .requestingHandoff)

        _ = try store.transition(requestID: requestID, to: .recording)
        _ = try store.transition(requestID: requestID, to: .stopRequested)
        _ = try store.transition(requestID: requestID, to: .transcribing)
        _ = try store.transition(requestID: requestID, to: .ready, resultText: "Hello world.")

        XCTAssertEqual(try store.consumeReadyResult(requestID: requestID), "Hello world.")
        XCTAssertNil(try store.consumeReadyResult(requestID: requestID))
        XCTAssertEqual(try store.load().phase, .consumed)
    }

    func testStaleRequestCannotTransitionOrConsumeCurrentResult() throws {
        let currentRequestID = UUID()
        _ = try store.beginRequest(requestID: currentRequestID)

        XCTAssertThrowsError(
            try store.transition(requestID: UUID(), to: .recording)
        ) { error in
            XCTAssertEqual(error as? MobileDictationExchangeError, .requestMismatch)
        }
        XCTAssertThrowsError(
            try store.consumeReadyResult(requestID: UUID())
        ) { error in
            XCTAssertEqual(error as? MobileDictationExchangeError, .requestMismatch)
        }
    }

    func testInvalidTransitionAndMissingReadyResultAreRejected() throws {
        let requestID = UUID()
        _ = try store.beginRequest(requestID: requestID)

        XCTAssertThrowsError(
            try store.transition(requestID: requestID, to: .ready, resultText: "Too soon")
        ) { error in
            XCTAssertEqual(
                error as? MobileDictationExchangeError,
                .invalidTransition(from: .requestingHandoff, to: .ready)
            )
        }

        _ = try store.transition(requestID: requestID, to: .recording)
        _ = try store.transition(requestID: requestID, to: .stopRequested)
        _ = try store.transition(requestID: requestID, to: .transcribing)
        XCTAssertThrowsError(
            try store.transition(requestID: requestID, to: .ready)
        ) { error in
            XCTAssertEqual(error as? MobileDictationExchangeError, .missingResult)
        }
    }

    func testPersistenceRoundTripsDatesUsingStableSchema() throws {
        let requestID = UUID()
        let date = Date(timeIntervalSince1970: 1_800_000_000)
        _ = try store.beginRequest(now: date, requestID: requestID)

        let loaded = try store.load()
        XCTAssertEqual(loaded.schemaVersion, 1)
        XCTAssertEqual(loaded.requestID, requestID)
        XCTAssertEqual(loaded.createdAt, date)
        XCTAssertEqual(loaded.updatedAt, date)
    }
}
