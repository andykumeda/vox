import Foundation

struct ChatMessage: Identifiable, Equatable, Sendable {
    enum Role: String, Sendable { case user, assistant }

    let id = UUID()
    let role: Role
    let text: String
}

/// Where a chat message goes. Resolved for every request, so a Settings change
/// applies to the next message, and shown in the chat window before sending.
struct ChatRoute: Sendable {
    let provider: DictationProvider
    let endpoint: URL
    let model: String
    let systemPrompt: String
    let timeout: TimeInterval
    let maxTokens: Int

    static func current() throws -> ChatRoute {
        let provider = try AppSettings.resolvedTextProvider(.chatProvider)
        let router = provider == .openrouter
        return try ChatRoute(
            provider: provider,
            endpoint: ServiceConfiguration.url(router ? .openrouterChatURL : .openaiChatURL),
            model: ServiceConfiguration.string(router ? .openrouterChatModel : .openaiChatModel),
            systemPrompt: ServiceConfiguration.string(.chatSystemPrompt),
            timeout: ServiceConfiguration.number(.chatTimeout),
            maxTokens: Int(ServiceConfiguration.number(.chatMaxTokens))
        )
    }
}

/// Messages are shown in the chat window. Provider text stays out of the log.
enum ChatError: LocalizedError {
    case missingAPIKey(DictationProvider)
    case provider(DictationProvider, status: Int?, detail: String?)
    case tokenLimit(Int)
    case filtered
    case empty
    case interrupted

    var errorDescription: String? {
        switch self {
        case .missingAPIKey(let provider):
            return "No \(provider.displayName) API key is saved. Add one in Settings, then try again."
        case .provider(let provider, let status, let detail):
            let summary = status.map { "\(provider.displayName) returned an error (HTTP \($0))." }
                ?? "\(provider.displayName) stopped this reply."
            return [summary, detail].compactMap { $0 }.joined(separator: " ")
        case .tokenLimit(let limit):
            return "The reply reached the \(limit)-token limit. Raise chatMaxTokens in Settings for longer replies."
        case .filtered:
            return "The provider’s content filter stopped this reply."
        case .empty:
            return "The model returned an empty reply."
        case .interrupted:
            return "The connection closed before the reply finished."
        }
    }
}

/// The shared session can leave the latest reply unencrypted in its disk cache.
let chatSession = URLSession(configuration: .ephemeral)

/// Sends the conversation to one configured chat-completions service and passes
/// reply text to `onText` as it arrives. Throws unless the reply is complete.
func streamChatReply(
    to messages: [ChatMessage],
    route: ChatRoute,
    apiKey: String?,
    session: URLSession = chatSession,
    onText: @MainActor (String) -> Void
) async throws {
    let key = apiKey?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    guard !key.isEmpty else { throw ChatError.missingAPIKey(route.provider) }

    var request = URLRequest(url: route.endpoint)
    request.httpMethod = "POST"
    request.timeoutInterval = route.timeout
    request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    // Newer OpenAI models reject max_tokens and any temperature except their
    // own default, so chat sends neither. OpenRouter accepts the same body.
    request.httpBody = try JSONSerialization.data(withJSONObject: [
        "model": route.model,
        "max_completion_tokens": route.maxTokens,
        "stream": true,
        "messages": [["role": "system", "content": route.systemPrompt]]
            + messages.map { ["role": $0.role.rawValue, "content": $0.text] },
    ] as [String: Any])

    let (bytes, response) = try await session.bytes(for: request)
    let status = (response as? HTTPURLResponse)?.statusCode ?? 0
    guard status == 200 else {
        var body = Data()
        for try await byte in bytes.prefix(16_384) { body.append(byte) }
        let detail = (try? JSONDecoder().decode(ChatChunk.self, from: body))?.error?.message
        throw ChatError.provider(route.provider, status: status, detail: detail)
    }

    var finishReason: String?
    var isDone = false
    var receivedText = false
    var line: [UInt8] = []
    // Split on newlines only: `bytes.lines` also breaks on Unicode separators,
    // which may appear unescaped inside a chunk's JSON.
    for try await byte in bytes {
        guard byte == UInt8(ascii: "\n") else {
            line.append(byte)
            continue
        }
        defer { line.removeAll(keepingCapacity: true) }
        // Blank lines and ": keep-alive" comments carry no data.
        guard line.starts(with: "data:".utf8) else { continue }
        let payload = String(decoding: line.dropFirst(5), as: UTF8.self)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if payload == "[DONE]" {
            isDone = true
            break
        }
        let chunk = try JSONDecoder().decode(ChatChunk.self, from: Data(payload.utf8))
        if let error = chunk.error {
            throw ChatError.provider(route.provider, status: nil, detail: error.message)
        }
        guard let choice = chunk.choices?.first else { continue }
        finishReason = choice.finish_reason ?? finishReason
        if let text = choice.delta?.content, !text.isEmpty {
            receivedText = true
            await onText(text)
        }
    }
    switch finishReason {
    case "length": throw ChatError.tokenLimit(route.maxTokens)
    case "content_filter": throw ChatError.filtered
    case nil where !isDone: throw ChatError.interrupted
    default: if !receivedText { throw ChatError.empty }
    }
}

private struct ChatChunk: Decodable {
    struct Choice: Decodable {
        struct Delta: Decodable { let content: String? }
        let delta: Delta?
        let finish_reason: String?
    }
    struct Failure: Decodable { let message: String? }

    let choices: [Choice]?
    let error: Failure?
}
