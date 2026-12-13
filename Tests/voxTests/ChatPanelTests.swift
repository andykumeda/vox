import AppKit
import XCTest
@testable import vox

@MainActor
final class ChatPanelTests: XCTestCase {
    private var sent: [[String]] = []
    private lazy var conversation = ChatConversation { [unowned self] messages, onText in
        await record(messages)
        await onText("Reply.")
    }
    /// Counts openings without showing the window, so running the tests never
    /// takes the keyboard from the app in use.
    private var openings = 0
    private lazy var panel = ChatPanel(conversation: conversation, show: { [unowned self] _ in openings += 1 })

    override func setUp() async throws {
        _ = NSApplication.shared
    }

    func testDictationOpensAnEditableDraftAndReturnSendsIt() async {
        panel.present(dictation: "What is the capital of France?")
        XCTAssertEqual(openings, 1)
        XCTAssertTrue(panel.window.firstResponder === panel.composer)
        XCTAssertEqual(panel.composer.string, "What is the capital of France?")
        XCTAssertTrue(conversation.messages.isEmpty, "Nothing is sent before Return")

        panel.composer.insertText("Spain?", replacementRange: NSRange(location: 23, length: 7))
        press(.return)
        XCTAssertEqual(panel.composer.string, "")
        XCTAssertTrue(panel.composer.isEmpty)
        await settle()
        XCTAssertEqual(sent, [["What is the capital of Spain?"]])
        XCTAssertEqual(conversation.messages.map(\.text), ["What is the capital of Spain?", "Reply."])
    }

    func testMoreDictationJoinsTheDraftAtTheCursor() {
        panel.present(dictation: "First sentence.")
        panel.present(dictation: "Second sentence.")
        XCTAssertEqual(panel.composer.string, "First sentence. Second sentence.")

        panel.composer.setSelectedRange(NSRange(location: 0, length: 15))
        panel.present(dictation: "Replacement.")
        XCTAssertEqual(panel.composer.string, "Replacement. Second sentence.")
    }

    func testShiftReturnAddsALineAndTheFieldGrows() {
        panel.present(dictation: "One")
        let height = panel.composer.height
        press(.return, modifiers: .shift)
        panel.composer.insertText("Two", replacementRange: panel.composer.selectedRange())
        XCTAssertEqual(panel.composer.string, "One\nTwo")
        XCTAssertGreaterThan(panel.composer.height, height)
        XCTAssertTrue(conversation.messages.isEmpty)
    }

    func testDraftHeightSettlesToTheWrappedText() async throws {
        panel.window.setContentSize(NSSize(width: 400, height: 460))
        panel.present(dictation: "How do I set up a Python project so the packages don't mix with other projects on this Mac?")
        try await Task.sleep(nanoseconds: 300_000_000)
        let composer = panel.composer
        let twoLines = 2 * composer.layoutManager!.defaultLineHeight(for: composer.font!)
        XCTAssertEqual(composer.height, twoLines)
        XCTAssertEqual(composer.enclosingScrollView?.contentSize.height, twoLines)
        XCTAssertEqual(panel.composer.enclosingScrollView?.hasVerticalScroller, false)
    }

    func testDraftWaitsWhileAReplyIsArriving() {
        XCTAssertTrue(conversation.send("Question"))
        panel.present(dictation: "Next question")
        press(.return)
        XCTAssertEqual(panel.composer.string, "Next question")
    }

    func testEscapeClosesTheWindowAndKeepsTheConversation() async {
        panel.present(dictation: "Question")
        press(.return)
        await settle()
        let closed = expectation(forNotification: NSWindow.willCloseNotification, object: panel.window)
        press(.escape)
        await fulfillment(of: [closed], timeout: 1)
        panel.present(dictation: "Follow-up")
        XCTAssertEqual(openings, 2)
        XCTAssertEqual(conversation.messages.map(\.text), ["Question", "Reply."])
    }

    func testVoxShortcutsDoNotTypeIntoTheDraft() {
        panel.present(dictation: "Draft")
        press(.modeToggle, modifiers: [.control, .option])
        XCTAssertEqual(panel.composer.string, "Draft")
    }

    func testWindowTakesTheKeyboardWithoutActivatingVox() {
        XCTAssertTrue(panel.window.styleMask.contains(.nonactivatingPanel))
        XCTAssertTrue(panel.window.canBecomeKey)
        XCTAssertFalse(panel.window.hidesOnDeactivate)
    }

    func testConversationStaysOutOfSavedWindowState() {
        XCTAssertFalse(panel.window.isRestorable)
    }

    func testEditingShortcutsHaveMenuItems() {
        let items = AppDelegate.makeMainMenu().items.first?.submenu?.items.filter { !$0.isSeparatorItem } ?? []
        XCTAssertEqual(items.map(\.keyEquivalent), ["z", "Z", "x", "c", "v", "a"])
        XCTAssertTrue(items.allSatisfy { $0.keyEquivalentModifierMask == .command && $0.action != nil })
    }

    // MARK: - Helpers

    private enum Key {
        case `return`, escape, modeToggle

        var code: UInt16 { switch self { case .return: return 36; case .escape: return 53; case .modeToggle: return 46 } }
        var characters: String { self == .escape ? "\u{1b}" : "\r" }
    }

    /// Delivers the event the way AppKit does, so `NSApp.currentEvent` is set.
    private func press(_ key: Key, modifiers: NSEvent.ModifierFlags = []) {
        let event = NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: modifiers, timestamp: 0,
            windowNumber: panel.window.windowNumber, context: nil, characters: key.characters,
            charactersIgnoringModifiers: key.characters, isARepeat: false, keyCode: key.code
        )!
        NSApp.postEvent(event, atStart: true)
        guard let next = NSApp.nextEvent(matching: .keyDown, until: .distantPast, inMode: .default, dequeue: true) else {
            return XCTFail("Key event was not delivered")
        }
        panel.window.sendEvent(next)
    }

    private func record(_ messages: [ChatMessage]) { sent.append(messages.map(\.text)) }

    private func settle() async {
        for _ in 0..<50 where conversation.isReplying { try? await Task.sleep(nanoseconds: 10_000_000) }
    }
}
