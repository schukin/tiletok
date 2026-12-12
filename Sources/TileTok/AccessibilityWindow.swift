import AppKit
import ApplicationServices

/// Thin wrapper around an Accessibility window element.
struct AccessibilityWindow {
    let element: AXUIElement
    let app: AXUIElement

    /// The focused window of the frontmost application.
    static func focused() -> AccessibilityWindow? {
        guard let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier else { return nil }
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 1.0)
        for attribute in [kAXFocusedWindowAttribute, kAXMainWindowAttribute] {
            if let window = app.element(for: attribute) {
                return AccessibilityWindow(element: window, app: app)
            }
        }
        return nil
    }

    var frame: CGRect? {
        guard let position = element.axValue(kAXPositionAttribute, as: CGPoint.self, type: .cgPoint),
              let size = element.axValue(kAXSizeAttribute, as: CGSize.self, type: .cgSize)
        else { return nil }
        return CGRect(origin: position, size: size)
    }

    var isFullScreen: Bool {
        element.bool("AXFullScreen") ?? false
    }

    var isResizable: Bool {
        var settable: DarwinBoolean = false
        let result = AXUIElementIsAttributeSettable(element, kAXSizeAttribute as CFString, &settable)
        return result == .success && settable.boolValue
    }

    /// Moves and resizes the window. Size is set before and after the move so
    /// the window can take its final size even when it crosses onto a display
    /// that is smaller or larger than the one it started on.
    func setFrame(_ frame: CGRect) {
        // Apps with AXEnhancedUserInterface on (many browser and web-view based
        // apps, apps using VoiceOver hooks) animate every attribute change and often end up
        // with the wrong frame; turn it off while we work.
        let enhancedUI = app.bool("AXEnhancedUserInterface") ?? false
        if enhancedUI { app.set("AXEnhancedUserInterface", kCFBooleanFalse) }
        defer { if enhancedUI { app.set("AXEnhancedUserInterface", kCFBooleanTrue) } }

        setSize(frame.size)
        setPosition(frame.origin)
        setSize(frame.size)
    }

    private func setPosition(_ point: CGPoint) {
        var point = point
        if let value = AXValueCreate(.cgPoint, &point) {
            element.set(kAXPositionAttribute, value)
        }
    }

    private func setSize(_ size: CGSize) {
        var size = size
        if let value = AXValueCreate(.cgSize, &size) {
            element.set(kAXSizeAttribute, value)
        }
    }
}

extension AXUIElement {
    fileprivate func copy(_ attribute: String) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(self, attribute as CFString, &value) == .success else { return nil }
        return value
    }

    fileprivate func element(for attribute: String) -> AXUIElement? {
        guard let value = copy(attribute), CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return (value as! AXUIElement)
    }

    fileprivate func bool(_ attribute: String) -> Bool? {
        copy(attribute) as? Bool
    }

    fileprivate func axValue<T>(_ attribute: String, as _: T.Type, type: AXValueType) -> T? {
        guard let value = copy(attribute), CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        let axValue = value as! AXValue
        let pointer = UnsafeMutablePointer<T>.allocate(capacity: 1)
        defer { pointer.deallocate() }
        guard AXValueGetValue(axValue, type, pointer) else { return nil }
        return pointer.pointee
    }

    @discardableResult
    fileprivate func set(_ attribute: String, _ value: CFTypeRef) -> Bool {
        AXUIElementSetAttributeValue(self, attribute as CFString, value) == .success
    }
}
