import AppKit
import ServiceManagement
import TileTokCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let tiler = WindowTiler()
    private var statusItem: NSStatusItem!
    private var failedShortcuts: [String] = []
    private var keyboardAccessTimer: Timer?

    private let accessibilityItem = NSMenuItem()
    private let keyboardItem = NSMenuItem(
        title: "Grant Input Monitoring Access…",
        action: #selector(grantKeyboardAccess),
        keyEquivalent: ""
    )
    private let launchAtLoginItem = NSMenuItem(
        title: "Launch at Login",
        action: #selector(toggleLaunchAtLogin),
        keyEquivalent: ""
    )

    func applicationDidFinishLaunching(_ notification: Notification) {
        registerHotKeys()
        setUpStatusItem()
        DebugCommands.install(tiler: tiler)
        enableLaunchAtLoginOnFirstRun()

        if !Permissions.isTrusted {
            Permissions.requestAccess()
        }
        watchKeyboardAccess()
    }

    /// Asks for Input Monitoring if TileTok doesn't have it, then waits for
    /// it and rebuilds the keyboard event tap the moment it is granted, since
    /// a tap made before then never sees the keys the user types.
    private func watchKeyboardAccess() {
        guard !Permissions.canListenToKeyboard else { return }
        log.notice("no input monitoring access; asking for it")
        Permissions.requestKeyboardAccess()
        keyboardAccessTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { _ in
            MainActor.assumeIsolated { [weak self] in
                guard let self, Permissions.canListenToKeyboard else { return }
                self.keyboardAccessTimer?.invalidate()
                self.keyboardAccessTimer = nil
                log.notice("input monitoring access granted; restarting keyboard event tap")
                _ = KeyboardTap.shared.restart()
                self.refreshMenu()
            }
        }
    }

    /// Turns Launch at Login on the first time TileTok runs. After that the
    /// menu toggle is the only thing that changes it, so turning it off sticks.
    private func enableLaunchAtLoginOnFirstRun() {
        let key = "DidSetUpLaunchAtLogin"
        guard !UserDefaults.standard.bool(forKey: key) else { return }
        do {
            if SMAppService.mainApp.status != .enabled {
                try SMAppService.mainApp.register()
            }
            UserDefaults.standard.set(true, forKey: key)
            log.info("launch at login enabled")
        } catch {
            log.error("couldn't enable launch at login: \(error.localizedDescription, privacy: .public)")
        }
        refreshMenu()
    }

    /// Catches the shortcuts two ways. The keyboard event tap sees keys before
    /// other apps' taps can swallow them, and swallows the ones it handles, so
    /// they never also reach the Carbon hotkeys. The Carbon hotkeys cover the
    /// cases a tap can't: before Accessibility access is granted, and while an
    /// app has Secure Keyboard Entry on (macOS hides keys from taps then).
    private func registerHotKeys() {
        var handlers: [Int64: () -> Void] = [:]
        for shortcut in Shortcut.all {
            let action = shortcut.action
            handlers[Int64(shortcut.keyCode)] = { [weak self] in
                log.notice("shortcut \(shortcut.keyEquivalent, privacy: .public) via event tap")
                self?.tiler.perform(action)
            }
        }
        _ = KeyboardTap.shared.start(handlers: handlers)

        for shortcut in Shortcut.all {
            let action = shortcut.action
            for modifiers in ShortcutModifiers.all {
                let ok = HotKeyCenter.shared.register(
                    keyCode: UInt32(shortcut.keyCode),
                    modifiers: modifiers.carbon
                ) { [weak self] in
                    log.notice("shortcut \(shortcut.keyEquivalent, privacy: .public) via Carbon hotkey")
                    self?.tiler.perform(action)
                }
                if !ok { failedShortcuts.append("\(modifiers.label) \(shortcut.title)") }
            }
        }
    }

    private func setUpStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem.button {
            let image = NSImage(systemSymbolName: "rectangle.split.2x2", accessibilityDescription: "TileTok")
            image?.isTemplate = true
            button.image = image
        }

        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false

        let header = NSMenuItem(title: "TileTok", action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)

        accessibilityItem.target = self
        menu.addItem(accessibilityItem)
        keyboardItem.target = self
        menu.addItem(keyboardItem)
        menu.addItem(.separator())

        for (index, shortcut) in Shortcut.all.enumerated() {
            if index == 4 { menu.addItem(.separator()) }
            let item = NSMenuItem(
                title: shortcut.title,
                action: #selector(menuTile(_:)),
                keyEquivalent: shortcut.keyEquivalent
            )
            item.keyEquivalentModifierMask = ShortcutModifiers.primary.menu
            item.toolTip = "Also works with Control + Option + Shift."
            item.target = self
            item.tag = index
            menu.addItem(item)
        }

        if !failedShortcuts.isEmpty {
            menu.addItem(.separator())
            let warning = NSMenuItem(
                title: "Some shortcuts are in use by another app",
                action: nil,
                keyEquivalent: ""
            )
            warning.isEnabled = false
            warning.toolTip = failedShortcuts.joined(separator: "\n")
            menu.addItem(warning)
        }

        menu.addItem(.separator())
        launchAtLoginItem.target = self
        menu.addItem(launchAtLoginItem)
        menu.addItem(NSMenuItem(title: "Quit TileTok", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))

        statusItem.menu = menu
        refreshMenu()
    }

    func menuWillOpen(_ menu: NSMenu) {
        refreshMenu()
    }

    private func refreshMenu() {
        if Permissions.isTrusted {
            accessibilityItem.title = "Accessibility access granted"
            accessibilityItem.action = nil
            accessibilityItem.isEnabled = false
        } else {
            accessibilityItem.title = "Grant Accessibility Access…"
            accessibilityItem.action = #selector(grantAccessibility)
            accessibilityItem.isEnabled = true
        }
        keyboardItem.isHidden = Permissions.canListenToKeyboard
        launchAtLoginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
    }

    @objc private func menuTile(_ sender: NSMenuItem) {
        tiler.perform(Shortcut.all[sender.tag].action)
    }

    @objc private func grantKeyboardAccess() {
        Permissions.requestKeyboardAccess()
        Permissions.openKeyboardSettings()
    }

    @objc private func grantAccessibility() {
        Permissions.requestAccess()
        Permissions.openAccessibilitySettings()
    }

    @objc private func toggleLaunchAtLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            let alert = NSAlert(error: error)
            alert.messageText = "Couldn't change Launch at Login"
            alert.runModal()
        }
        refreshMenu()
    }
}
