import CoreGraphics

/// All rectangles in TileTokCore use a top-left-origin global coordinate space
/// (y grows downward), matching the Accessibility API.

public enum Edge: Sendable, CaseIterable {
    case left, right, top, bottom
}

public enum Corner: Sendable, CaseIterable {
    case topLeft, topRight, bottomLeft, bottomRight
}

public enum TileAction: Hashable, Sendable {
    case edge(Edge)
    case corner(Corner)
    /// The display's whole usable area.
    case fill

    /// Number of sizes a shortcut cycles through on one display before moving
    /// to the next display.
    public var stepCount: Int {
        switch self {
        case .edge: Layout.edgeFractions.count
        case .corner, .fill: 1
        }
    }
}

public enum Layout {
    /// Successive sizes for an edge shortcut: 50% → 66% → 33%.
    public static let edgeFractions: [(numerator: CGFloat, denominator: CGFloat)] = [
        (1, 2), (2, 3), (1, 3),
    ]

    /// The frame a window should occupy for `action` at `step` on a display
    /// whose usable area is `screen`.
    public static func frame(for action: TileAction, step: Int, in screen: CGRect) -> CGRect {
        switch action {
        case .edge(let edge):
            let fraction = edgeFractions[step % edgeFractions.count]
            let scale = fraction.numerator / fraction.denominator
            switch edge {
            case .left:
                let width = (screen.width * scale).rounded()
                return CGRect(x: screen.minX, y: screen.minY, width: width, height: screen.height)
            case .right:
                let width = (screen.width * scale).rounded()
                return CGRect(x: screen.maxX - width, y: screen.minY, width: width, height: screen.height)
            case .top:
                let height = (screen.height * scale).rounded()
                return CGRect(x: screen.minX, y: screen.minY, width: screen.width, height: height)
            case .bottom:
                let height = (screen.height * scale).rounded()
                return CGRect(x: screen.minX, y: screen.maxY - height, width: screen.width, height: height)
            }
        case .corner(let corner):
            let width = (screen.width / 2).rounded()
            let height = (screen.height / 2).rounded()
            switch corner {
            case .topLeft:
                return CGRect(x: screen.minX, y: screen.minY, width: width, height: height)
            case .topRight:
                return CGRect(x: screen.maxX - width, y: screen.minY, width: width, height: height)
            case .bottomLeft:
                return CGRect(x: screen.minX, y: screen.maxY - height, width: width, height: height)
            case .bottomRight:
                return CGRect(x: screen.maxX - width, y: screen.maxY - height, width: width, height: height)
            }
        case .fill:
            return screen
        }
    }
}

/// Where a window was tiled: which shortcut, which size in its cycle, and on
/// which display.
public struct Placement: Equatable, Sendable {
    public var action: TileAction
    public var step: Int
    public var screen: CGRect

    public init(action: TileAction, step: Int, screen: CGRect) {
        self.action = action
        self.step = step
        self.screen = screen
    }

    public var frame: CGRect {
        Layout.frame(for: action, step: step, in: screen)
    }
}

public enum Planner {
    /// Decides where a window goes when a shortcut is pressed.
    ///
    /// - Parameters:
    ///   - action: The shortcut that was pressed.
    ///   - window: The window's current frame.
    ///   - screens: Usable areas of all displays, in the order "next display"
    ///     should follow. Must not be empty.
    ///   - previous: The placement TileTok last applied to this window, if the
    ///     window hasn't moved since. This lets the cycle continue for windows
    ///     that couldn't take the exact size (minimum sizes, terminal grids).
    ///   - tolerance: How close (in points) a frame must be to count as
    ///     already tiled when there is no `previous` placement.
    public static func next(
        action: TileAction,
        window: CGRect,
        screens: [CGRect],
        previous: Placement? = nil,
        tolerance: CGFloat = 2
    ) -> Placement {
        precondition(!screens.isEmpty, "Planner needs at least one screen")

        var screenIndex = Self.screenIndex(for: window, in: screens)
        var currentStep: Int?

        if let previous, previous.action == action,
           let index = screens.firstIndex(of: previous.screen) {
            screenIndex = index
            currentStep = previous.step
        } else {
            let screen = screens[screenIndex]
            currentStep = (0..<action.stepCount).first { step in
                Layout.frame(for: action, step: step, in: screen)
                    .isApproximately(window, tolerance: tolerance)
            }
        }

        guard let step = currentStep else {
            return Placement(action: action, step: 0, screen: screens[screenIndex])
        }
        if step + 1 < action.stepCount {
            return Placement(action: action, step: step + 1, screen: screens[screenIndex])
        }
        let nextScreen = screens[(screenIndex + 1) % screens.count]
        return Placement(action: action, step: 0, screen: nextScreen)
    }

    /// The display holding most of the window, or the nearest one if the
    /// window is entirely off-screen.
    public static func screenIndex(for window: CGRect, in screens: [CGRect]) -> Int {
        var best = 0
        var bestArea: CGFloat = 0
        for (index, screen) in screens.enumerated() {
            let overlap = screen.intersection(window)
            let area = overlap.isNull ? 0 : overlap.width * overlap.height
            if area > bestArea {
                bestArea = area
                best = index
            }
        }
        if bestArea > 0 { return best }

        let center = CGPoint(x: window.midX, y: window.midY)
        return screens.indices.min { a, b in
            screens[a].distanceSquared(to: center) < screens[b].distanceSquared(to: center)
        } ?? 0
    }
}

extension CGRect {
    public func isApproximately(_ other: CGRect, tolerance: CGFloat) -> Bool {
        abs(minX - other.minX) <= tolerance
            && abs(minY - other.minY) <= tolerance
            && abs(width - other.width) <= tolerance
            && abs(height - other.height) <= tolerance
    }

    fileprivate func distanceSquared(to point: CGPoint) -> CGFloat {
        let dx = point.x - midX
        let dy = point.y - midY
        return dx * dx + dy * dy
    }
}
