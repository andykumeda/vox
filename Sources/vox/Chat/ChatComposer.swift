import AppKit
import SwiftUI

/// The chat message field. Return sends, Shift-Return adds a line and Escape
/// closes the window.
final class ChatComposer: NSTextView, ObservableObject {
    private static let maximumLines: CGFloat = 6

    @Published private(set) var isEmpty = true
    @Published private(set) var height: CGFloat = 16

    /// Returns false to keep the draft.
    var onSend: (String) -> Bool = { _ in false }

    static func make() -> ChatComposer {
        // TextKit 1 gives a reliable height for the growing field.
        let composer = ChatComposer(usingTextLayoutManager: false)
        composer.font = .systemFont(ofSize: NSFont.systemFontSize)
        composer.textColor = .labelColor
        composer.drawsBackground = false
        composer.isRichText = false
        composer.allowsUndo = true
        // Questions often contain code, which curly quotes and long dashes break.
        composer.isAutomaticQuoteSubstitutionEnabled = false
        composer.isAutomaticDashSubstitutionEnabled = false
        composer.isVerticallyResizable = true
        composer.autoresizingMask = .width
        composer.textContainer?.widthTracksTextView = true
        composer.textContainer?.lineFragmentPadding = 0
        composer.setAccessibilityLabel("Message")
        return composer
    }

    /// Adds dictated text at the cursor, or over the selection.
    func insertDictation(_ text: String) {
        let selection = selectedRange()
        let before = (string as NSString).substring(to: selection.location)
        let separator = before.last.map { !$0.isWhitespace } ?? false ? " " : ""
        breakUndoCoalescing()
        insertText(separator + text, replacementRange: selection)
        breakUndoCoalescing()
        scrollRangeToVisible(selectedRange())
    }

    func submit() {
        guard onSend(string) else { return }
        insertText("", replacementRange: NSRange(location: 0, length: (string as NSString).length))
    }

    override func doCommand(by selector: Selector) {
        switch selector {
        case #selector(insertNewline(_:)) where NSApp.currentEvent?.modifierFlags.contains(.shift) != true:
            submit()
        case #selector(cancelOperation(_:)):
            window?.performClose(nil)
        default:
            super.doCommand(by: selector)
        }
    }

    override func keyDown(with event: NSEvent) {
        // Vox listens for its shortcuts without consuming them, so they also
        // arrive here as typing.
        let shortcuts = [
            AppSettings.recordHotkey, AppSettings.modeToggleHotkey,
            AppSettings.meetingHotkey, AppSettings.pasteLastHotkey,
        ]
        if let flags = event.cgEvent?.flags,
           shortcuts.contains(where: { HotkeyMonitor.matches(keycode: event.keyCode, flags: flags, hotkey: $0) }) {
            return
        }
        super.keyDown(with: event)
    }

    override func didChangeText() {
        super.didChangeText()
        isEmpty = string.isEmpty
        updateHeight()
    }

    override func setFrameSize(_ newSize: NSSize) {
        let widthChanged = newSize.width != frame.width
        super.setFrameSize(newSize)
        // Wrapping depends on the width. This runs during layout, so publish after it.
        if widthChanged { DispatchQueue.main.async { [weak self] in self?.updateHeight() } }
    }

    private func updateHeight() {
        guard let layoutManager, let textContainer, let font else { return }
        layoutManager.ensureLayout(for: textContainer)
        let line = layoutManager.defaultLineHeight(for: font)
        let used = layoutManager.usedRect(for: textContainer).height
        height = min(max(used, line), line * Self.maximumLines)
    }
}

struct ChatComposerField: NSViewRepresentable {
    let composer: ChatComposer

    func makeNSView(context: Context) -> NSScrollView {
        // No scroller: where scroll bars are always visible, showing one would
        // rewrap the text and change the height that decides whether it shows.
        let scrollView = NSScrollView()
        scrollView.drawsBackground = false
        scrollView.documentView = composer
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {}
}
