import AppKit
import os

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
    private struct Displays { var main = CGRect.zero; var others: [CGRect] = [] }
    /// Written on the main thread, read on the pointer thread.
    private let displays = OSAllocatedUnfairLock(initialState: Displays())
    private let logger = Logger(subsystem: "io.github.tophyp.docklock", category: "pointer")
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    private var pointerLoop: CFRunLoop!
    private var activity: NSObjectProtocol?

    func start() {
        refreshDisplays()
        startPointerThread()
        // Stops macOS from slowing down the app while it is in the background.
        activity = ProcessInfo.processInfo.beginActivity(
            options: [.userInitiatedAllowingIdleSystemSleep, .latencyCritical], reason: "Handling pointer movement")
        // Stops macOS from ignoring the mouse for a moment after the pointer is repositioned.
        CGEventSource(stateID: .combinedSessionState)?.localEventsSuppressionInterval = 0
        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in self?.refreshDisplays() }
        // Notices permission being granted, and releases the tap if it is revoked.
        let timer = Timer(timeInterval: 2, repeats: true) { [weak self] _ in self?.update() }
        RunLoop.main.add(timer, forMode: .common)
        update()
    }

    /// The system waits for the tap on every mouse movement, so it gets its own
    /// thread where menus and permission checks can never hold it up.
    private func startPointerThread() {
        let ready = DispatchSemaphore(value: 0)
        let thread = Thread { [self] in
            pointerLoop = CFRunLoopGetCurrent()
            RunLoop.current.add(Port(), forMode: .common) // keeps the loop alive without a tap
            ready.signal()
            while true { CFRunLoopRun() }
        }
        thread.name = "DockLock pointer"
        thread.qualityOfService = .userInteractive
        thread.start()
        ready.wait()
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
        let layout = Displays(main: CGDisplayBounds(mainID),
                              others: ids.prefix(Int(n)).filter { $0 != mainID }.map(CGDisplayBounds))
        displays.withLock { $0 = layout }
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
        CFRunLoopAddSource(pointerLoop, source, .commonModes)
        CGEvent.tapEnable(tap: newTap, enable: true)
    }

    private func stopTap() {
        guard let tap else { return }
        CGEvent.tapEnable(tap: tap, enable: false)
        CFRunLoopRemoveSource(pointerLoop, source, .commonModes)
        CFMachPortInvalidate(tap)
        self.tap = nil
        source = nil
    }

    /// Runs on the pointer thread. `tap` itself is only touched on the main thread.
    private func handle(_ type: CGEventType, _ event: CGEvent) {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            logger.error("tap disabled by system, type \(type.rawValue)")
            DispatchQueue.main.async { [self] in
                if let tap, AXIsProcessTrusted() { CGEvent.tapEnable(tap: tap, enable: true) }
            }
            return
        }
        let began = DispatchTime.now().uptimeNanoseconds
        let layout = displays.withLock { $0 }
        if let p = clamp(event.location, main: layout.main, others: layout.others) {
            event.location = p
            CGWarpMouseCursorPosition(p)
            // Cancels the brief pointer freeze macOS applies after a warp.
            CGAssociateMouseAndMouseCursorPosition(1)
        }
        let ms = (DispatchTime.now().uptimeNanoseconds - began) / 1_000_000
        if ms >= 20 { logger.error("slow pointer event: \(ms) ms") }
    }
}
