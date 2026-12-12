import Foundation
import Carbon.HIToolbox

public struct Hotkey: Codable, Equatable, Sendable {
    public var key: Key
    public var modifiers: Set<Modifier>
    public var triggerMode: TriggerMode
    public var enabled: Bool

    public init(key: Key, modifiers: Set<Modifier>, triggerMode: TriggerMode, enabled: Bool) {
        self.key = key
        self.modifiers = modifiers
        self.triggerMode = triggerMode
        self.enabled = enabled
    }

    public var isValid: Bool {
        switch key {
        case .fn, .modifier:
            return modifiers.isEmpty
        case .keycode:
            return !modifiers.isEmpty
        }
    }

    /// Enabled shortcuts with the same key and modifiers collide across trigger modes.
    public static func conflict(_ a: Hotkey, _ b: Hotkey) -> Bool {
        guard a.enabled, b.enabled else { return false }
        return a.key == b.key && a.modifiers == b.modifiers
    }

    static func conflictMessage(for bindings: [(String, Hotkey)]) -> String? {
        for (index, (name, key)) in bindings.enumerated() {
            if let other = bindings.prefix(index).first(where: { conflict($0.1, key) }) {
                return "“\(other.0)” and “\(name)” share a shortcut. Change or disable one."
            }
        }
        return nil
    }
}

public enum Key: Codable, Equatable, Sendable {
    case fn
    case keycode(UInt16)
    case modifier(Modifier)
}

public enum Modifier: String, Codable, CaseIterable, Sendable {
    case command
    case control
    case option
    case shift
}

public enum TriggerMode: String, Codable, Sendable {
    case pressHold
    case tapToggle
}

public extension Hotkey {
    static let defaultRecord = Hotkey(
        key: .fn,
        modifiers: [],
        triggerMode: .pressHold,
        enabled: true
    )

    static let defaultModeToggle = Hotkey(
        key: .keycode(UInt16(kVK_ANSI_M)),
        modifiers: [.control, .option],
        triggerMode: .tapToggle,
        enabled: true
    )

    static let defaultMeeting = Hotkey(
        key: .keycode(UInt16(kVK_ANSI_M)),
        modifiers: [.command, .shift],
        triggerMode: .tapToggle,
        enabled: true
    )

    /// Re-paste the last completed dictation. Disabled by default — user opts in
    /// from Settings → Hotkeys. The combo is only a placeholder until then.
    static let defaultPasteLast = Hotkey(
        key: .keycode(UInt16(kVK_ANSI_V)),
        modifiers: [.command, .control, .option],
        triggerMode: .tapToggle,
        enabled: false
    )
}
