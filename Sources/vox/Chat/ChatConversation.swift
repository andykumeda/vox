import Foundation

/// The conversation in the AI chat window. It lives in memory only: New Chat
/// clears it, and quitting Vox discards it.
@MainActor
final class ChatConversation: ObservableObject {
    typealias Reply = (_ messages: [ChatMessage], _ onText: @MainActor (String) -> Void) async throws -> Void

    @Published private(set) var messages: [ChatMessage] = []
    @Published private(set) var isReplying = false
    @Published private(set) var failure: String?
    /// The reply being received. Pieces can arrive faster than the window can
    /// draw them, so this is not published: the window polls it instead.
    private(set) var arrivingText = ""

    private let reply: Reply
    private var task: Task<Void, Never>?
    private var request = 0

    init(reply: @escaping Reply = ChatConversation.liveReply) {
        self.reply = reply
    }

    /// The last question has no complete answer, and nothing is on its way.
    var canRetry: Bool {
        !isReplying && (failure != nil || messages.last?.role == .user)
    }

    /// Returns false, leaving the caller's draft in place, when there is
    /// nothing to send or a reply is still arriving.
    func send(_ text: String) -> Bool {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !isReplying else { return false }
        messages.append(ChatMessage(role: .user, text: text))
        requestReply()
        return true
    }

    func retry() {
        guard canRetry else { return }
        if messages.last?.role == .assistant { messages.removeLast() }
        requestReply()
    }

    /// Ends the current reply and keeps the text received so far.
    func stop() {
        guard isReplying else { return }
        task?.cancel()
        finishReply()
    }

    func reset() {
        stop()
        messages = []
        failure = nil
    }

    private func requestReply() {
        request += 1
        isReplying = true
        failure = nil
        let current = request
        let history = messages
        task = Task {
            var failure: String?
            do {
                try await reply(history) { text in
                    if isReplying, request == current { arrivingText += text }
                }
            } catch {
                failure = error.localizedDescription
            }
            // Stop or New Chat may have ended this reply already.
            guard isReplying, request == current else { return }
            finishReply(failure: failure)
        }
    }

    private func finishReply(failure: String? = nil) {
        if !arrivingText.isEmpty {
            messages.append(ChatMessage(role: .assistant, text: arrivingText))
            arrivingText = ""
        }
        self.failure = failure
        isReplying = false
    }

    nonisolated private static func liveReply(
        to messages: [ChatMessage],
        onText: @MainActor (String) -> Void
    ) async throws {
        let startedAt = Date()
        func elapsed() -> String { String(format: "%.3f", Date().timeIntervalSince(startedAt)) }
        do {
            let route = try ChatRoute.current()
            dlog("chat request provider=\(route.provider.rawValue) messages=\(messages.count)")
            try await streamChatReply(
                to: messages,
                route: route,
                apiKey: KeychainStore(account: route.provider.keychainAccount).read(),
                onText: onText
            )
            dlog("chat reply complete elapsed=\(elapsed())s")
        } catch {
            var status = "none"
            if case ChatError.provider(_, let code?, _) = error { status = String(code) }
            dlog("chat reply ended early type=\(type(of: error)) status=\(status) cancelled=\(Task.isCancelled) elapsed=\(elapsed())s")
            throw error
        }
    }
}
