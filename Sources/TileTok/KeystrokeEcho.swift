@preconcurrency import CoreGraphics
import Foundation

/// Lets keystroke visualizers show TileTok's shortcuts.
///
/// `KeyboardTap` swallows shortcuts at the HID level, before anything at the
/// session level, where visualizers listen, can see them. So each swallowed
/// event is echoed: a marked copy is posted at the session level, and a tap at
/// the tail of that level swallows the copy once the other taps have seen it,
/// before it can reach the Carbon hotkeys or the focused app. Posting there
/// also skips the HID-level taps, where other apps may claim the same keys.
///
/// The tap has its own thread so that slow Accessibility calls on the main
/// thread can't make macOS time it out and let a copy through.
final class KeystrokeEcho: @unchecked Sendable {
    static let shared = KeystrokeEcho()

    private static let marker: Int64 = 0x5449_4C45 // 'TILE'

    /// Set once, before the tap's thread starts.
    private var tap: CFMachPort?

    private init() {}

    /// Does nothing if the tap is already running.
    @MainActor
    func start() {
        guard tap == nil else { return }

        let mask = CGEventMask(1 << CGEventType.keyDown.rawValue) | CGEventMask(1 << CGEventType.keyUp.rawValue)
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .tailAppendEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: { _, type, event, _ in
                KeystrokeEcho.shared.handle(type: type, event: event)
            },
            userInfo: nil
        ) else {
            log.error("couldn't create keystroke echo tap")
            return
        }
        self.tap = tap

        let thread = Thread {
            let source = CFMachPortCreateRunLoopSource(nil, tap, 0)
            CFRunLoopAddSource(CFRunLoopGetCurrent(), source, .commonModes)
            CGEvent.tapEnable(tap: tap, enable: true)
            CFRunLoopRun()
        }
        thread.name = "KeystrokeEcho"
        thread.qualityOfService = .userInteractive
        thread.start()
    }

    /// Shows a swallowed key event to session-level taps. Skipped when the tap
    /// that cleans up the copy isn't running.
    @MainActor
    func echo(_ event: CGEvent) {
        guard let tap, CGEvent.tapIsEnabled(tap: tap), let copy = Self.markedCopy(of: event) else { return }
        copy.post(tap: .cgSessionEventTap)
    }

    static func markedCopy(of event: CGEvent) -> CGEvent? {
        guard let copy = event.copy() else { return nil }
        copy.setIntegerValueField(.eventSourceUserData, value: marker)
        return copy
    }

    static func isEcho(_ event: CGEvent) -> Bool {
        event.getIntegerValueField(.eventSourceUserData) == marker
    }

    private func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            log.error("keystroke echo tap was disabled (\(type.rawValue)); re-enabling")
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return Unmanaged.passUnretained(event)
        default:
            return Self.isEcho(event) ? nil : Unmanaged.passUnretained(event)
        }
    }
}
