import AppKit
import ApplicationServices

/// Thin wrapper around an Accessibility window element.
struct AccessibilityWindow {
    let element: AXUIElement
    let app: AXUIElement

    /// The focused window of the frontmost application.
    ///
    /// Every candidate is checked to be a real window with a readable frame:
    /// on macOS 27, AXFocusedWindow can return the application element itself
    /// (role AXApplication) or a zero-size element instead of a window.
    static func focused(pid targetPID: pid_t? = nil) -> AccessibilityWindow? {
        guard let pid = targetPID ?? NSWorkspace.shared.frontmostApplication?.processIdentifier else { return nil }
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 1.0)

        var candidates: [(source: String, element: AXUIElement)] = []
        for attribute in [kAXFocusedWindowAttribute, kAXMainWindowAttribute] {
            if let window = app.element(for: attribute) {
                candidates.append((attribute, window))
            }
        }
        let systemWide = AXUIElementCreateSystemWide()
        if let focusedElement = systemWide.element(for: kAXFocusedUIElementAttribute),
           let window = focusedElement.element(for: kAXWindowAttribute) {
            candidates.append(("system-wide focused element's window", window))
        }
        for (index, window) in (app.elements(for: kAXWindowsAttribute) ?? []).enumerated() {
            candidates.append(("AXWindows[\(index)]", window))
        }

        for candidate in candidates {
            let window = AccessibilityWindow(element: candidate.element, app: app)
            let role = candidate.element.string(kAXRoleAttribute) ?? "nil"
            let subrole = candidate.element.string(kAXSubroleAttribute) ?? "nil"
            let frame = window.frame
            log.debug("candidate \(candidate.source, privacy: .public): role=\(role, privacy: .public) subrole=\(subrole, privacy: .public) frame=\(String(describing: frame), privacy: .public)")
            guard role == kAXWindowRole, let frame, frame.width > 0, frame.height > 0 else { continue }
            if subrole == kAXStandardWindowSubrole || subrole == "nil" {
                return window
            }
        }
        if candidates.contains(where: { $0.element.string(kAXRoleAttribute) == kAXApplicationRole }) {
            // Seen on macOS 27 after WindowServer restarts without a reboot:
            // Accessibility hands back the app element for every window, for
            // every app, until the Mac is restarted.
            log.error("Accessibility returned the app element in place of its windows; restart the Mac to fix")
        } else {
            log.error("no usable window among \(candidates.count) candidates")
        }
        return nil
    }

    var frame: CGRect? {
        guard let position = element.axValue(kAXPositionAttribute, as: CGPoint.self, type: .cgPoint),
              let size = element.axValue(kAXSizeAttribute, as: CGSize.self, type: .cgSize)
        else { return nil }
        return CGRect(origin: position, size: size)
    }

    /// Describes what the Accessibility API returns for this window, for
    /// diagnosing apps or OS versions where reading the frame fails.
    func diagnostics() -> String {
        var lines: [String] = []
        for attribute in [kAXPositionAttribute, kAXSizeAttribute, "AXFrame", kAXRoleAttribute, kAXTitleAttribute] {
            var value: CFTypeRef?
            let error = AXUIElementCopyAttributeValue(element, attribute as CFString, &value)
            var detail = "error=\(error.rawValue)"
            if let value {
                let typeID = CFGetTypeID(value)
                detail += " type=\(CFCopyTypeIDDescription(typeID) as String? ?? "?")"
                if typeID == AXValueGetTypeID() {
                    detail += " axType=\(AXValueGetType(value as! AXValue).rawValue)"
                }
                detail += " value=\(String(describing: value))"
            }
            var settable: DarwinBoolean = false
            let settableError = AXUIElementIsAttributeSettable(element, attribute as CFString, &settable)
            detail += " settable=\(settable.boolValue)(\(settableError.rawValue))"
            lines.append("\(attribute): \(detail)")
        }
        var names: CFArray?
        let namesError = AXUIElementCopyAttributeNames(element, &names)
        lines.append("attributeNames error=\(namesError.rawValue) names=\((names as? [String])?.joined(separator: ",") ?? "nil")")
        return lines.joined(separator: " | ")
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

    fileprivate func elements(for attribute: String) -> [AXUIElement]? {
        guard let value = copy(attribute), CFGetTypeID(value) == CFArrayGetTypeID() else { return nil }
        return (value as! [AnyObject]).compactMap { item in
            CFGetTypeID(item) == AXUIElementGetTypeID() ? (item as! AXUIElement) : nil
        }
    }

    fileprivate func string(_ attribute: String) -> String? {
        copy(attribute) as? String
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
