import AppKit

/// Watches pointer movement and keeps it off the edges that would summon the Dock.
final class DockLocker {
    enum State { case needsPermission, locked, paused }

    var onChange: () -> Void = {}
    var paused = UserDefaults.standard.bool(forKey: "paused") {
        didSet { UserDefaults.standard.set(paused, forKey: "paused"); update() }
    }
    private(set) var state = State.needsPermission {
        didSet { if state != oldValue { onChange() } }
    }
    private var mainBounds = CGRect.zero
    private var otherBounds: [CGRect] = []
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?

    func start() {
        refreshDisplays()
        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in self?.refreshDisplays() }
        // Notices permission being granted, and releases the tap if it is revoked.
        let timer = Timer(timeInterval: 2, repeats: true) { [weak self] _ in self?.update() }
        RunLoop.main.add(timer, forMode: .common)
        update()
    }

    private func update() {
        guard AXIsProcessTrusted() else { stopTap(); state = .needsPermission; return }
        if paused { stopTap(); state = .paused; return }
        if tap == nil { startTap() }
        state = tap == nil ? .needsPermission : .locked
    }

    private func refreshDisplays() {
        var ids = [CGDirectDisplayID](repeating: 0, count: 32)
        var n: UInt32 = 0
        guard CGGetActiveDisplayList(32, &ids, &n) == .success else { return }
        let mainID = CGMainDisplayID()
        mainBounds = CGDisplayBounds(mainID)
        otherBounds = ids.prefix(Int(n)).filter { $0 != mainID }.map(CGDisplayBounds)
    }

    private func startTap() {
        let types: [CGEventType] = [.mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged]
        let mask = types.reduce(CGEventMask(0)) { $0 | (1 << CGEventMask($1.rawValue)) }
        guard let newTap = CGEvent.tapCreate(
            tap: .cghidEventTap, place: .headInsertEventTap, options: .defaultTap, eventsOfInterest: mask,
            callback: { _, type, event, info in
                Unmanaged<DockLocker>.fromOpaque(info!).takeUnretainedValue().handle(type, event)
                return Unmanaged.passUnretained(event)
            }, userInfo: Unmanaged.passUnretained(self).toOpaque()) else { return }
        tap = newTap
        source = CFMachPortCreateRunLoopSource(nil, newTap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: newTap, enable: true)
    }

    private func stopTap() {
        guard let tap else { return }
        CGEvent.tapEnable(tap: tap, enable: false)
        CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        CFMachPortInvalidate(tap)
        self.tap = nil
        source = nil
    }

    private func handle(_ type: CGEventType, _ event: CGEvent) {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap, AXIsProcessTrusted() { CGEvent.tapEnable(tap: tap, enable: true) }
        } else if let p = clamp(event.location, main: mainBounds, others: otherBounds) {
            event.location = p
            CGWarpMouseCursorPosition(p)
            // Cancels the brief pointer freeze macOS applies after a warp.
            CGAssociateMouseAndMouseCursorPosition(1)
        }
    }
}
