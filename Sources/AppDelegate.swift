import AppKit
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let locker = DockLocker()
    private let menu = NSMenu()
    private var statusItem: NSStatusItem!

    func applicationDidFinishLaunching(_ notification: Notification) {
        requireInstalledCopy()
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        menu.delegate = self
        statusItem.menu = menu
        locker.onChange = { [weak self] in self?.refreshIcon() }
        locker.start()
        refreshIcon()
        if !UserDefaults.standard.bool(forKey: "welcomed") {
            welcome()
        } else if locker.state == .needsPermission {
            askForPermission()
        }
    }

    /// Permission and login settings do not stick to a copy run from the disk image.
    private func requireInstalledCopy() {
        let path = Bundle.main.bundlePath
        guard path.hasPrefix("/Volumes/") || path.contains("/AppTranslocation/") else { return }
        let alert = NSAlert()
        alert.messageText = "Move DockLock to Applications first"
        alert.informativeText = "Drag DockLock into your Applications folder, then open it from there."
        alert.addButton(withTitle: "Quit")
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
        exit(0)
    }

    private func welcome() {
        let alert = NSAlert()
        alert.messageText = "Welcome to DockLock"
        alert.informativeText = """
        DockLock keeps the Dock on your main display, so it no longer jumps to another monitor.

        It needs Accessibility permission to do this. On the next screen, choose Open System Settings \
        and turn on DockLock. It uses this only to track and adjust the pointer position.

        You can find DockLock in the menu bar.
        """
        alert.addButton(withTitle: "Continue")
        alert.showsSuppressionButton = true
        alert.suppressionButton?.title = "Start DockLock when I log in"
        alert.suppressionButton?.state = .on
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
        UserDefaults.standard.set(true, forKey: "welcomed")
        if alert.suppressionButton?.state == .on { setLogin(true) }
        if locker.state == .needsPermission { askForPermission() }
    }

    private func askForPermission() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
    }

    private var statusText: String {
        switch locker.state {
        case .locked: return "Dock is locked to the main display"
        case .paused: return "DockLock is paused"
        case .needsPermission: return "DockLock needs Accessibility permission"
        }
    }

    private func refreshIcon() {
        let symbol: String
        switch locker.state {
        case .locked: symbol = "lock.fill"
        case .paused: symbol = "lock.open"
        case .needsPermission: symbol = "exclamationmark.lock"
        }
        statusItem.button?.image = NSImage(systemSymbolName: symbol, accessibilityDescription: statusText)
        statusItem.button?.toolTip = statusText
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        menu.addItem(withTitle: statusText, action: nil, keyEquivalent: "")
        menu.addItem(.separator())
        if locker.state == .needsPermission {
            add("Open Accessibility Settings…", #selector(openSettings))
        }
        add("Lock Dock", #selector(toggleLock)).state = locker.paused ? .off : .on
        add("Start at Login", #selector(toggleLogin)).state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit DockLock", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    }

    @discardableResult
    private func add(_ title: String, _ action: Selector) -> NSMenuItem {
        let item = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
        item.target = self
        return item
    }

    @objc private func openSettings() {
        askForPermission()
        NSWorkspace.shared.open(URL(string:
            "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }

    @objc private func toggleLock() { locker.paused.toggle() }

    @objc private func toggleLogin() { setLogin(SMAppService.mainApp.status != .enabled) }

    private func setLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            let alert = NSAlert(error: error)
            alert.messageText = "Couldn’t change the login setting"
            NSApp.activate(ignoringOtherApps: true)
            alert.runModal()
        }
    }
}
