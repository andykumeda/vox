import XCTest
@testable import vox
@testable import VoxCore

final class ChatClientTests: XCTestCase {
    private let route = ChatRoute(
        provider: .openrouter,
        endpoint: URL(string: "https://chat.example/v1/chat/completions")!,
        model: "test/model",
        systemPrompt: "Test instructions.",
        timeout: 17,
        maxTokens: 321
    )

    override func tearDown() {
        URLProtocolStub.handler = nil
        super.tearDown()
    }

    func testRepliesAreNotCachedOnDisk() {
        XCTAssertEqual(chatSession.configuration.urlCache?.diskCapacity ?? 0, 0)
    }

    func testStreamsReplyFromTheConfiguredServiceWithTheWholeConversation() async throws {
        var body: [String: Any] = [:]
        stub(stream: """
        : OPENROUTER PROCESSING

        data: {"choices":[{"delta":{"role":"assistant","content":""},"finish_reason":null}]}\r
        data: {"choices":[{"delta":{"content":"First\u{2028}"},"finish_reason":null}]}

        data: {"choices":[{"delta":{"content":"second."},"finish_reason":null}]}

        data: {"choices":[{"delta":{},"finish_reason":"stop"}]}

        data: {"choices":[],"usage":{"total_tokens":9}}

        data: [DONE]

        """) { request in
            XCTAssertEqual(request.url, self.route.endpoint)
            XCTAssertEqual(request.timeoutInterval, 17)
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-key")
            body = try XCTUnwrap(JSONSerialization.jsonObject(with: Self.bodyData(of: request)) as? [String: Any])
        }

        let reply = try await collect([
            ChatMessage(role: .user, text: "Question one"),
            ChatMessage(role: .assistant, text: "Answer one"),
            ChatMessage(role: .user, text: "Question two"),
        ], apiKey: " test-key\n")

        XCTAssertEqual(reply, "First\u{2028}second.")
        XCTAssertEqual(body["model"] as? String, "test/model")
        XCTAssertEqual(body["stream"] as? Bool, true)
        XCTAssertEqual(body["max_completion_tokens"] as? Int, 321)
        XCTAssertNil(body["max_tokens"], "Newer OpenAI models reject max_tokens")
        XCTAssertNil(body["temperature"], "Newer OpenAI models reject a custom temperature")
        XCTAssertEqual(body["messages"] as? [[String: String]], [
            ["role": "system", "content": "Test instructions."],
            ["role": "user", "content": "Question one"],
            ["role": "assistant", "content": "Answer one"],
            ["role": "user", "content": "Question two"],
        ])
    }

    func testRejectedRequestReportsTheProviderAndIsNotSentElsewhere() async {
        var requests = 0
        stub(stream: #"{"error":{"code":402,"message":"Insufficient credits."}}"#, status: 402) { _ in requests += 1 }
        await assertFailure("OpenRouter returned an error (HTTP 402). Insufficient credits.")
        XCTAssertEqual(requests, 1)
    }

    func testUnreadableErrorBodyStillReportsTheStatus() async {
        stub(stream: "<html>Bad gateway</html>", status: 502)
        await assertFailure("OpenRouter returned an error (HTTP 502).")
    }

    func testMissingKeySendsNothing() async {
        stub(stream: "") { _ in XCTFail("No request should be sent without a key") }
        for key in [nil, "", " \n"] {
            await assertFailure("No OpenRouter API key is saved. Add one in Settings, then try again.", apiKey: key)
        }
    }

    func testIncompleteRepliesKeepTheirTextAndAreReported() async {
        let text = #"data: {"choices":[{"delta":{"content":"Partial"},"finish_reason":null}]}"# + "\n\n"
        let cases = [
            (#"data: {"error":{"code":502,"message":"Provider disconnected."},"choices":[{"delta":{"content":""},"finish_reason":"error"}]}"#,
             "OpenRouter stopped this reply. Provider disconnected."),
            (#"data: {"choices":[{"delta":{},"finish_reason":"length"}]}"# + "\n\ndata: [DONE]",
             "The reply reached the 321-token limit. Raise chatMaxTokens in Settings for longer replies."),
            (#"data: {"choices":[{"delta":{},"finish_reason":"content_filter"}]}"# + "\n\ndata: [DONE]",
             "The provider’s content filter stopped this reply."),
            ("", "The connection closed before the reply finished."),
        ]
        for (ending, message) in cases {
            stub(stream: text + ending + "\n\n")
            await assertFailure(message, partialReply: "Partial")
        }
    }

    func testReplyWithoutTextIsReported() async {
        stub(stream: #"data: {"choices":[{"delta":{"content":""},"finish_reason":"stop"}]}"# + "\n\ndata: [DONE]\n\n")
        await assertFailure("The model returned an empty reply.")
    }

    // MARK: - Helpers

    private func stub(stream: String, status: Int = 200, inspect: @escaping (URLRequest) throws -> Void = { _ in }) {
        URLProtocolStub.handler = { request in
            try inspect(request)
            let response = HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!
            return (response, Data(stream.utf8))
        }
    }

    @MainActor
    private func collect(_ messages: [ChatMessage], apiKey: String?, into reply: inout String) async throws {
        try await streamChatReply(
            to: messages, route: route, apiKey: apiKey, session: URLProtocolStub.makeSession()
        ) { reply += $0 }
    }

    @MainActor
    private func collect(_ messages: [ChatMessage], apiKey: String?) async throws -> String {
        var reply = ""
        try await collect(messages, apiKey: apiKey, into: &reply)
        return reply
    }

    @MainActor
    private func assertFailure(
        _ message: String, partialReply: String = "", apiKey: String? = "test-key",
        file: StaticString = #filePath, line: UInt = #line
    ) async {
        var reply = ""
        do {
            try await collect([ChatMessage(role: .user, text: "Question")], apiKey: apiKey, into: &reply)
            XCTFail("Expected: \(message)", file: file, line: line)
        } catch {
            XCTAssertEqual(error.localizedDescription, message, file: file, line: line)
        }
        XCTAssertEqual(reply, partialReply, file: file, line: line)
    }

    private static func bodyData(of request: URLRequest) -> Data {
        guard let stream = request.httpBodyStream else { return request.httpBody ?? Data() }
        stream.open()
        defer { stream.close() }
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        while case let count = stream.read(&buffer, maxLength: buffer.count), count > 0 {
            data.append(contentsOf: buffer[..<count])
        }
        return data
    }
}
