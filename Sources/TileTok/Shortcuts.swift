import AppKit
import Carbon.HIToolbox
import TileTokCore

struct Shortcut {
    let title: String
    let keyCode: Int
    /// Key equivalent shown next to the menu item.
    let keyEquivalent: String
    let action: TileAction

    /// Control + Option + Shift for every shortcut.
    static let carbonModifiers = UInt32(controlKey | optionKey | shiftKey)
    static let menuModifiers: NSEvent.ModifierFlags = [.control, .option, .shift]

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
    ]

    private static func functionKey(_ key: Int) -> String {
        String(Character(UnicodeScalar(UInt32(key))!))
    }
}
