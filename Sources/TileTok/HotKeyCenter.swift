import Carbon.HIToolbox

/// Registers system-wide hotkeys through the Carbon hotkey API, which works
/// without Accessibility or Input Monitoring permission.
@MainActor
final class HotKeyCenter {
    static let shared = HotKeyCenter()

    private static let signature: OSType = 0x5449_4C45 // 'TILE'

    private var handlers: [UInt32: () -> Void] = [:]
    private var hotKeyRefs: [EventHotKeyRef] = []
    private var eventHandler: EventHandlerRef?
    private var nextID: UInt32 = 1

    private init() {}

    /// Returns false if the combination is already taken by another app.
    @discardableResult
    func register(keyCode: UInt32, modifiers: UInt32, handler: @escaping () -> Void) -> Bool {
        installEventHandlerIfNeeded()

        let id = nextID
        nextID += 1

        var ref: EventHotKeyRef?
        let hotKeyID = EventHotKeyID(signature: Self.signature, id: id)
        let status = RegisterEventHotKey(keyCode, modifiers, hotKeyID, GetApplicationEventTarget(), 0, &ref)
        log.notice("register hotkey keyCode=\(keyCode) modifiers=\(modifiers) id=\(id) status=\(status)")
        guard status == noErr, let ref else { return false }

        hotKeyRefs.append(ref)
        handlers[id] = handler
        return true
    }

    private func fire(_ id: UInt32) {
        handlers[id]?()
    }

    private func installEventHandlerIfNeeded() {
        guard eventHandler == nil else { return }
        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let installStatus = InstallEventHandler(
            GetApplicationEventTarget(),
            { _, event, _ in
                var hotKeyID = EventHotKeyID()
                let status = GetEventParameter(
                    event,
                    EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID),
                    nil,
                    MemoryLayout<EventHotKeyID>.size,
                    nil,
                    &hotKeyID
                )
                guard status == noErr, hotKeyID.signature == HotKeyCenter.signature else {
                    return OSStatus(eventNotHandledErr)
                }
                let id = hotKeyID.id
                log.notice("hotkey event id=\(id)")
                // Carbon delivers application-target events on the main thread.
                MainActor.assumeIsolated {
                    HotKeyCenter.shared.fire(id)
                }
                return noErr
            },
            1,
            &eventType,
            nil,
            &eventHandler
        )
        log.info("install hotkey handler status=\(installStatus)")
    }
}
