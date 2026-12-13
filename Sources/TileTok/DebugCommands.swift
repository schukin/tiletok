import AppKit
import TileTokCore

/// Lets you trigger tiling from the command line, for testing without
/// pressing the hotkeys. Off unless enabled with:
///
///     defaults write com.schukin.tiletok EnableDebugCommands -bool YES
///
/// Then post a distributed notification named `com.schukin.tiletok.tile`
/// whose object is "<action>" or "<action> <bundle id>", where action is one
/// of left, right, top, bottom, topLeft, topRight, bottomLeft, bottomRight,
/// fill.
/// Without a bundle id it acts on the frontmost app.
@MainActor
enum DebugCommands {
    static let notificationName = Notification.Name("com.schukin.tiletok.tile")

    private static let actions: [String: TileAction] = [
        "left": .edge(.left), "right": .edge(.right),
        "top": .edge(.top), "bottom": .edge(.bottom),
        "topLeft": .corner(.topLeft), "topRight": .corner(.topRight),
        "bottomLeft": .corner(.bottomLeft), "bottomRight": .corner(.bottomRight),
        "fill": .fill,
    ]

    static func install(tiler: WindowTiler) {
        guard UserDefaults.standard.bool(forKey: "EnableDebugCommands") else { return }
        log.info("debug commands enabled")
        DistributedNotificationCenter.default().addObserver(
            forName: notificationName, object: nil, queue: .main
        ) { notification in
            let parts = (notification.object as? String ?? "").split(separator: " ").map(String.init)
            MainActor.assumeIsolated {
                guard let name = parts.first, let action = actions[name] else {
                    log.error("debug: unknown command \(parts.joined(separator: " "), privacy: .public)")
                    return
                }
                var pid: pid_t?
                if parts.count > 1 {
                    pid = NSRunningApplication.runningApplications(withBundleIdentifier: parts[1]).first?.processIdentifier
                    if pid == nil {
                        log.error("debug: \(parts[1], privacy: .public) isn't running")
                        return
                    }
                }
                tiler.perform(action, pid: pid)
            }
        }
    }
}
