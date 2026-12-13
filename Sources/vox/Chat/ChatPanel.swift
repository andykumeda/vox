import AppKit
import SwiftUI

/// Takes the keyboard without activating Vox, so closing it returns the user
/// to the app they were working in.
final class ChatWindow: NSPanel {
    override func cancelOperation(_ sender: Any?) {
        performClose(sender)
    }
}

/// The mini AI chat window. Dictation in AI chat mode lands in its message
/// field; nothing is sent until the user presses Return.
@MainActor
final class ChatPanel {
    static let shared = ChatPanel()

    let conversation: ChatConversation
    let composer = ChatComposer.make()
    private(set) lazy var window = makeWindow()
    private let show: (ChatWindow) -> Void

    init(
        conversation: ChatConversation? = nil,
        show: @escaping (ChatWindow) -> Void = { $0.makeKeyAndOrderFront(nil) }
    ) {
        let conversation = conversation ?? ChatConversation()
        self.conversation = conversation
        self.show = show
        composer.onSend = { conversation.send($0) }
    }

    func present(dictation text: String) {
        composer.insertDictation(text)
        window.setFrameOrigin(MeetingHUDPanel.visibleOrigin(
            for: window.frame, screens: NSScreen.screens.map(\.visibleFrame)
        ))
        show(window)
        // SwiftUI attaches the message field during layout.
        window.layoutIfNeeded()
        window.makeFirstResponder(composer)
    }

    private func makeWindow() -> ChatWindow {
        let window = ChatWindow(
            contentRect: NSRect(x: 0, y: 0, width: 400, height: 460),
            styleMask: [.titled, .closable, .resizable, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        window.title = "AI Chat"
        window.isReleasedWhenClosed = false
        // Otherwise macOS can save a picture of the conversation to disk.
        window.isRestorable = false
        window.tabbingMode = .disallowed
        window.standardWindowButton(.miniaturizeButton)?.isHidden = true
        window.standardWindowButton(.zoomButton)?.isHidden = true
        window.isFloatingPanel = true
        window.hidesOnDeactivate = false
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        let content = NSHostingView(rootView: ChatView(conversation: conversation, composer: composer))
        content.sizingOptions = []
        window.contentView = content
        window.contentMinSize = NSSize(width: 300, height: 260)

        let newChat = NSTitlebarAccessoryViewController()
        newChat.layoutAttribute = .trailing
        newChat.view = NSHostingView(rootView: NewChatButton(conversation: conversation))
        newChat.view.frame.size = newChat.view.fittingSize
        window.addTitlebarAccessoryViewController(newChat)

        window.center()
        window.setFrameAutosaveName("AIChatWindow")
        return window
    }
}

private struct NewChatButton: View {
    @ObservedObject var conversation: ChatConversation

    var body: some View {
        Button { conversation.reset() } label: {
            Image(systemName: "square.and.pencil")
        }
        .buttonStyle(.borderless)
        .disabled(conversation.messages.isEmpty)
        .help("New chat")
        .accessibilityLabel("New chat")
        .padding(.horizontal, 10)
    }
}
