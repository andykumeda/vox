import XCTest
@testable import vox

@MainActor
final class ChatConversationTests: XCTestCase {
    /// Delivers replies step by step. It ignores cancellation, so a test can
    /// also deliver text that was already on its way when the user pressed Stop.
    @MainActor
    private final class Service {
        var requests: [[String]] = []
        var steps: [CheckedContinuation<String?, Error>] = []

        func reply(_ messages: [ChatMessage], _ onText: @MainActor (String) -> Void) async throws {
            requests.append(messages.map(\.text))
            while let text = try await withCheckedThrowingContinuation({ steps.append($0) }) {
                onText(text)
            }
        }
    }

    private struct Failure: LocalizedError { var errorDescription: String? { "Service failed." } }

    private let service = Service()
    private lazy var conversation = ChatConversation { [service] in try await service.reply($0, $1) }

    func testReplyStreamsIntoOneMessageAndFollowUpsCarryTheConversation() async {
        XCTAssertTrue(conversation.send("  First question \n"))
        await settle()
        XCTAssertTrue(conversation.isReplying)
        await deliver("Part one, ")
        await deliver("part two.")
        XCTAssertEqual(conversation.arrivingText, "Part one, part two.")
        await finish()
        XCTAssertEqual(conversation.messages.map(\.text), ["First question", "Part one, part two."])
        XCTAssertEqual(conversation.arrivingText, "")
        XCTAssertFalse(conversation.isReplying)
        XCTAssertFalse(conversation.canRetry)

        XCTAssertTrue(conversation.send("Follow-up"))
        await settle()
        XCTAssertEqual(service.requests.last, ["First question", "Part one, part two.", "Follow-up"])
        await finish()
    }

    func testEmptyDraftsAndDraftsSentDuringAReplyAreRefused() async {
        XCTAssertFalse(conversation.send(" \n"))
        XCTAssertTrue(conversation.send("Question"))
        await settle()
        XCTAssertFalse(conversation.send("Too early"))
        XCTAssertEqual(conversation.messages.map(\.text), ["Question"])
        XCTAssertEqual(service.requests.count, 1)
        await finish()
    }

    func testRetryReplacesAnIncompleteReply() async {
        _ = conversation.send("Question")
        await settle()
        await deliver("Partial")
        await finish(throwing: Failure())
        XCTAssertEqual(conversation.failure, "Service failed.")
        XCTAssertEqual(conversation.messages.map(\.text), ["Question", "Partial"])
        XCTAssertTrue(conversation.canRetry)

        conversation.retry()
        await settle()
        XCTAssertNil(conversation.failure)
        XCTAssertEqual(service.requests, [["Question"], ["Question"]])
        await deliver("Complete")
        await finish()
        XCTAssertEqual(conversation.messages.map(\.text), ["Question", "Complete"])
    }

    func testStopKeepsReceivedTextAndIgnoresLaterText() async {
        _ = conversation.send("Question")
        await settle()
        await deliver("Received")
        conversation.stop()
        XCTAssertFalse(conversation.isReplying)
        await deliver(" late")
        await finish(throwing: CancellationError())
        XCTAssertEqual(conversation.messages.map(\.text), ["Question", "Received"])
        XCTAssertNil(conversation.failure)
        XCTAssertFalse(conversation.canRetry)
    }

    func testStopBeforeAnyTextOffersRetry() async {
        _ = conversation.send("Question")
        await settle()
        conversation.stop()
        await finish(throwing: CancellationError())
        XCTAssertTrue(conversation.canRetry)
        XCTAssertNil(conversation.failure)
    }

    func testNewChatClearsTheConversationAndAnOldReplyCannotReturn() async {
        _ = conversation.send("Old question")
        await settle()
        conversation.reset()
        XCTAssertTrue(conversation.messages.isEmpty)

        _ = conversation.send("New question")
        await settle()
        await deliver("Old answer")
        await finish(throwing: Failure())
        XCTAssertEqual(conversation.messages.map(\.text), ["New question"])
        XCTAssertEqual(conversation.arrivingText, "")
        XCTAssertTrue(conversation.isReplying, "The old request must not end the new one")
        XCTAssertNil(conversation.failure)
        XCTAssertEqual(service.requests.last, ["New question"])
        await finish()
    }

    /// Continues the oldest unfinished request.
    private func deliver(_ text: String) async {
        let step = service.steps.removeFirst()
        step.resume(returning: text)
        await settle()
        // Keep the same request at the front for the next step.
        service.steps.insert(service.steps.removeLast(), at: 0)
    }

    private func finish(throwing error: Error? = nil) async {
        let step = service.steps.removeFirst()
        if let error { step.resume(throwing: error) } else { step.resume(returning: nil) }
        await settle()
    }

    private func settle() async {
        for _ in 0..<20 { await Task.yield() }
    }
}
