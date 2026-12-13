import AppKit
import Carbon.HIToolbox
import TileTokCore

/// The menu advertises the primary chord. Both global listeners also accept
/// the original Shift chord for people who already use it.
struct ShortcutModifiers {
    let menu: NSEvent.ModifierFlags
    let carbon: UInt32
    let label: String

    static let primary = ShortcutModifiers(
        menu: [.control, .option, .command],
        carbon: UInt32(controlKey | optionKey | cmdKey),
        label: "⌃⌥⌘"
    )
    static let original = ShortcutModifiers(
        menu: [.control, .option, .shift],
        carbon: UInt32(controlKey | optionKey | shiftKey),
        label: "⌃⌥⇧"
    )
    static let all = [primary, original]

    static func matches(_ flags: CGEventFlags) -> Bool {
        // Arrow keys can include Fn and numeric-pad flags. Ignore those,
        // Caps Lock and device-specific bits, but require an exact chord.
        let modifiers = NSEvent.ModifierFlags(rawValue: UInt(flags.rawValue))
            .intersection([.control, .option, .command, .shift])
        return all.contains { $0.menu == modifiers }
    }
}

struct Shortcut {
    let title: String
    let keyCode: Int
    /// Key equivalent shown next to the menu item.
    let keyEquivalent: String
    let action: TileAction

    static let all: [Shortcut] = [
        Shortcut(title: "Left  (½ → ⅔ → ⅓ → next display)", keyCode: kVK_LeftArrow,
                 keyEquivalent: functionKey(NSLeftArrowFunctionKey), action: .edge(.left)),
        Shortcut(title: "Right  (½ → ⅔ → ⅓ → next display)", keyCode: kVK_RightArrow,
                 keyEquivalent: functionKey(NSRightArrowFunctionKey), action: .edge(.right)),
        Shortcut(title: "Top  (½ → ⅔ → ⅓ → next display)", keyCode: kVK_UpArrow,
                 keyEquivalent: functionKey(NSUpArrowFunctionKey), action: .edge(.top)),
        Shortcut(title: "Bottom  (½ → ⅔ → ⅓ → next display)", keyCode: kVK_DownArrow,
                 keyEquivalent: functionKey(NSDownArrowFunctionKey), action: .edge(.bottom)),
        Shortcut(title: "Top Left Quarter", keyCode: kVK_ANSI_LeftBracket,
                 keyEquivalent: "[", action: .corner(.topLeft)),
        Shortcut(title: "Top Right Quarter", keyCode: kVK_ANSI_RightBracket,
                 keyEquivalent: "]", action: .corner(.topRight)),
        Shortcut(title: "Bottom Left Quarter", keyCode: kVK_ANSI_Semicolon,
                 keyEquivalent: ";", action: .corner(.bottomLeft)),
        Shortcut(title: "Bottom Right Quarter", keyCode: kVK_ANSI_Quote,
                 keyEquivalent: "'", action: .corner(.bottomRight)),
        Shortcut(title: "Full Screen  (again → next display)", keyCode: kVK_ANSI_F,
                 keyEquivalent: "f", action: .fill),
    ]

    private static func functionKey(_ key: Int) -> String {
        String(Character(UnicodeScalar(UInt32(key))!))
    }
}
