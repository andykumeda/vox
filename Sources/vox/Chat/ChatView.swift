import AppKit
import SwiftUI

struct ChatView: View {
    @ObservedObject var conversation: ChatConversation
    @ObservedObject var composer: ChatComposer
    @State private var route = Self.currentRoute()

    var body: some View {
        VStack(spacing: 0) {
            if conversation.messages.isEmpty {
                Text("Speak or type a message, edit it if you like, then press Return to send it.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(24)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                transcript
            }
            Divider()
            composerBar
        }
        .onReceive(
            NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)
                .receive(on: RunLoop.main)
        ) { _ in route = Self.currentRoute() }
    }

    // MARK: - Transcript

    /// The newest question and its reply fill the window, so the question can
    /// sit at the top while the reply streams in below it.
    private var transcript: some View {
        let start = conversation.messages.lastIndex { $0.role == .user } ?? 0
        let question = conversation.messages[start].id
        return GeometryReader { viewport in
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        ForEach(conversation.messages[..<start]) { ChatMessageRow(message: $0) }
                        VStack(alignment: .leading, spacing: 14) {
                            ForEach(conversation.messages[start...]) { ChatMessageRow(message: $0) }
                            replyStatus
                        }
                        .padding(.vertical, 14)
                        .frame(minHeight: viewport.size.height, alignment: .top)
                        .id(question)
                    }
                    .padding(.horizontal, 14)
                }
                .onChange(of: question) { id in
                    DispatchQueue.main.async { proxy.scrollTo(id, anchor: .top) }
                }
            }
        }
    }

    @ViewBuilder
    private var replyStatus: some View {
        if conversation.isReplying {
            TimelineView(.periodic(from: .now, by: 0.05)) { _ in
                if conversation.arrivingText.isEmpty {
                    ProgressView()
                        .controlSize(.small)
                        .accessibilityLabel("Waiting for a reply")
                } else {
                    ArrivingReply(text: conversation.arrivingText)
                }
            }
        } else if conversation.canRetry {
            VStack(alignment: .leading, spacing: 6) {
                if let failure = conversation.failure {
                    Label(failure, systemImage: "exclamationmark.triangle")
                        .font(.callout)
                        .textSelection(.enabled)
                }
                Button("Try Again") { conversation.retry() }
            }
        }
    }

    // MARK: - Composer

    private var composerBar: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .bottom, spacing: 8) {
                ChatComposerField(composer: composer)
                    .frame(height: composer.height)
                    .overlay(alignment: .topLeading) {
                        if composer.isEmpty {
                            Text("Message")
                                .foregroundStyle(.tertiary)
                                .allowsHitTesting(false)
                                .accessibilityHidden(true)
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color(nsColor: .separatorColor)))
                sendButton
            }
            HStack {
                Text(route)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help("Messages go to this model. Change it in Settings.")
                Spacer(minLength: 12)
                Text("⇧↩ New line")
                    .fixedSize()
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding(12)
    }

    private var sendButton: some View {
        let isReplying = conversation.isReplying
        return Button {
            if isReplying { conversation.stop() } else { composer.submit() }
        } label: {
            Image(systemName: isReplying ? "stop.circle.fill" : "arrow.up.circle.fill")
                .font(.system(size: 26))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(Color.accentColor)
        }
        .buttonStyle(.plain)
        .disabled(!isReplying && composer.isEmpty)
        .help(isReplying ? "Stop this reply" : "Send (Return)")
        .accessibilityLabel(isReplying ? "Stop reply" : "Send message")
    }

    private static func currentRoute() -> String {
        do {
            let route = try ChatRoute.current()
            return "\(route.model) · \(route.provider.displayName)"
        } catch { return error.localizedDescription }
    }
}

/// A reply that is still being received. SwiftUI lays out a whole `Text` again
/// for every change, so finished lines stay separate to keep long replies smooth.
private struct ArrivingReply: View {
    let text: String

    var body: some View {
        let reply = formattedReply(text)
        let lines = reply.characters.split(separator: "\n", omittingEmptySubsequences: false).map {
            $0.isEmpty ? AttributedString(" ") : AttributedString(reply[$0.startIndex..<$0.endIndex])
        }
        VStack(alignment: .leading, spacing: 0) {
            ForEach(lines.indices, id: \.self) { Text(lines[$0]) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct ChatMessageRow: View {
    let message: ChatMessage
    @State private var copied = false

    var body: some View {
        switch message.role {
        case .user:
            Text(message.text)
                .textSelection(.enabled)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color.accentColor.opacity(0.15), in: RoundedRectangle(cornerRadius: 12))
                .padding(.leading, 40)
                .frame(maxWidth: .infinity, alignment: .trailing)
        case .assistant:
            VStack(alignment: .leading, spacing: 6) {
                Text(formattedReply(message.text))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(message.text, forType: .string)
                    copied = true
                } label: {
                    Label(copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc")
                        .font(.caption)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .task(id: copied) {
                    guard copied else { return }
                    try? await Task.sleep(nanoseconds: 1_500_000_000)
                    copied = false
                }
            }
        }
    }
}

private func formattedReply(_ reply: String) -> AttributedString {
    var text = renderMarkdown(
        // The renderer already leaves a blank line after a code block.
        reply.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "```\n\n", with: "```\n"),
        headingSizes: [15, 14, 13],
        codeColor: .primary
    )
    while text.characters.last?.isNewline == true { text.characters.removeLast() }
    return text
}
