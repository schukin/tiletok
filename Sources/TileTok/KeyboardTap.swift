@preconcurrency import CoreGraphics
import Foundation

/// Catches TileTok's shortcuts with a keyboard event tap at the HID level,
/// inserted ahead of other apps' taps, and swallows the matching key events.
/// It sees the keys the user types only with Input Monitoring access, which
/// a tap checks when it is created, so `restart` it once access is granted.
///
/// Carbon hotkeys are matched after every app's event tap has seen the key, so
/// another app's tap that consumes the combination stops them from firing.
/// Catching the keys here first avoids that. Needs the Accessibility
/// (Device Control and Data Access) permission; `start` returns false if the
/// tap can't be created.
@MainActor
final class KeyboardTap {
    static let shared = KeyboardTap()

    /// Exactly these modifiers must be held (Command must not be).
    private static let required: CGEventFlags = [.maskControl, .maskAlternate, .maskShift]
    private static let considered: CGEventFlags = [.maskControl, .maskAlternate, .maskShift, .maskCommand]

    private var handlers: [Int64: () -> Void] = [:]
    private var swallowedKeyUps: Set<Int64> = []
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?

    private init() {}

    var isRunning: Bool { tap != nil }

    func start(handlers: [Int64: () -> Void]) -> Bool {
        self.handlers = handlers
        guard tap == nil else { return true }

        let mask = CGEventMask(1 << CGEventType.keyDown.rawValue) | CGEventMask(1 << CGEventType.keyUp.rawValue)
        guard let tap = CGEvent.tapCreate(
            tap: .cghidEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: { _, type, event, _ in
                MainActor.assumeIsolated {
                    KeyboardTap.shared.handle(type: type, event: event)
                }
            },
            userInfo: nil
        ) else {
            log.error("couldn't create keyboard event tap")
            return false
        }

        let source = CFMachPortCreateRunLoopSource(nil, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        self.tap = tap
        self.source = source
        log.notice("keyboard event tap started (input monitoring=\(Permissions.canListenToKeyboard))")
        return true
    }

    /// Replaces the tap with a new one, so it picks up permissions granted
    /// since it was created.
    func restart() -> Bool {
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        if let tap {
            CGEvent.tapEnable(tap: tap, enable: false)
            CFMachPortInvalidate(tap)
        }
        tap = nil
        source = nil
        swallowedKeyUps.removeAll()
        return start(handlers: handlers)
    }

    private func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            // macOS turns a tap off if it is slow or the user's input
            // disables it; turn it straight back on.
            log.error("keyboard event tap was disabled (\(type.rawValue)); re-enabling")
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return Unmanaged.passUnretained(event)

        case .keyDown:
            let flags = event.flags
            guard flags.contains(Self.required) else {
                return Unmanaged.passUnretained(event)
            }
            let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
            let isRepeat = event.getIntegerValueField(.keyboardEventAutorepeat) != 0
            // Logged with Command too, to spot keyboards or remappers (a
            // "hyper" key) that add it.
            log.notice("⌃⌥⇧ key down keyCode=\(keyCode) flags=0x\(String(flags.rawValue, radix: 16), privacy: .public) repeat=\(isRepeat)")
            guard flags.intersection(Self.considered) == Self.required,
                  let handler = handlers[keyCode] else {
                return Unmanaged.passUnretained(event)
            }
            swallowedKeyUps.insert(keyCode)
            if !isRepeat {
                // Run outside the tap callback so slow Accessibility calls
                // can't make macOS time the tap out.
                DispatchQueue.main.async { handler() }
            }
            return nil

        case .keyUp:
            let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
            if swallowedKeyUps.remove(keyCode) != nil { return nil }
            return Unmanaged.passUnretained(event)

        default:
            return Unmanaged.passUnretained(event)
        }
    }
}
