import AppKit
import ApplicationServices

enum Permissions {
    static var isTrusted: Bool {
        AXIsProcessTrusted()
    }

    /// Shows the system prompt that sends the user to Privacy & Security ›
    /// Accessibility, where TileTok must be switched on to move windows.
    static func requestAccess() {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

    /// Whether TileTok may read keyboard input (Input Monitoring). Without it
    /// the keyboard event tap still gets synthetic key events but not the
    /// keys the user actually types.
    static var canListenToKeyboard: Bool {
        CGPreflightListenEventAccess()
    }

    /// Adds TileTok to Input Monitoring and shows the system prompt the
    /// first time.
    static func requestKeyboardAccess() {
        _ = CGRequestListenEventAccess()
    }

    static func openKeyboardSettings() {
        let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent")!
        NSWorkspace.shared.open(url)
    }

    static func openAccessibilitySettings() {
        let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
        NSWorkspace.shared.open(url)
    }
}
