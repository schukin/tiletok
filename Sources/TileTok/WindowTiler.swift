import AppKit
import TileTokCore

/// Applies tiling shortcuts to the focused window.
@MainActor
final class WindowTiler {
    private struct Record {
        let window: AXUIElement
        let frame: CGRect
        let placement: Placement
    }

    /// Placements TileTok applied recently, so a window that couldn't take the
    /// exact target size (minimum sizes, terminal grids) still advances
    /// through the cycle on the next press.
    private var history: [Record] = []
    private let historyLimit = 32

    func perform(_ action: TileAction) {
        guard Permissions.isTrusted else {
            Permissions.requestAccess()
            return
        }
        guard let window = AccessibilityWindow.focused(),
              let frame = window.frame,
              !window.isFullScreen
        else {
            NSSound.beep()
            return
        }

        let screens = Self.screenFrames()
        guard !screens.isEmpty else { return }

        let previous = history.last { record in
            CFEqual(record.window, window.element) && record.frame.isApproximately(frame, tolerance: 1)
        }?.placement

        let placement = Planner.next(action: action, window: frame, screens: screens, previous: previous)
        window.setFrame(placement.frame)

        let applied = window.frame ?? placement.frame
        history.removeAll { CFEqual($0.window, window.element) }
        history.append(Record(window: window.element, frame: applied, placement: placement))
        if history.count > historyLimit { history.removeFirst(history.count - historyLimit) }
    }

    /// Usable area (excluding menu bar and Dock) of every display, converted
    /// to the Accessibility API's top-left-origin coordinates and ordered
    /// left-to-right, then top-to-bottom.
    static func screenFrames() -> [CGRect] {
        guard let primary = NSScreen.screens.first else { return [] }
        let primaryTop = primary.frame.maxY
        return NSScreen.screens
            .map { screen in
                let visible = screen.visibleFrame
                return CGRect(
                    x: visible.minX,
                    y: primaryTop - visible.maxY,
                    width: visible.width,
                    height: visible.height
                )
            }
            .sorted { ($0.minX, $0.minY) < ($1.minX, $1.minY) }
    }
}
