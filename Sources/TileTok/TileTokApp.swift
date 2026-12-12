import AppKit

@main
@MainActor
enum TileTokApp {
    static let delegate = AppDelegate()

    static func main() {
        let app = NSApplication.shared
        app.delegate = delegate
        // Menu bar only: no Dock icon, no main menu. LSUIElement in Info.plist
        // does the same for the bundled app; this covers `swift run`.
        app.setActivationPolicy(.accessory)
        app.run()
    }
}
