// DockLock: keeps the macOS Dock on the main display by stopping the pointer
// just short of the exposed bottom edge of every other display.
import ApplicationServices
import Foundation

if CommandLine.arguments.contains("--self-test") { exit(selfTest() ? 0 : 1) }

func log(_ s: String) { FileHandle.standardError.write(Data("\(Date()) \(s)\n".utf8)) }

var mainBounds = CGRect.zero
var otherBounds: [CGRect] = []
var tap: CFMachPort?

func refreshDisplays() {
    var ids = [CGDirectDisplayID](repeating: 0, count: 32)
    var n: UInt32 = 0
    guard CGGetActiveDisplayList(32, &ids, &n) == .success else { return }
    let mainID = CGMainDisplayID()
    mainBounds = CGDisplayBounds(mainID)
    otherBounds = ids.prefix(Int(n)).filter { $0 != mainID }.map(CGDisplayBounds)
    log("displays: main \(mainBounds), others \(otherBounds)")
}

func startTap() -> Bool {
    let types: [CGEventType] = [.mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged]
    let mask = types.reduce(CGEventMask(0)) { $0 | (1 << CGEventMask($1.rawValue)) }
    tap = CGEvent.tapCreate(tap: .cghidEventTap, place: .headInsertEventTap, options: .defaultTap,
                            eventsOfInterest: mask, callback: { _, type, event, _ in
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
        } else if let p = clamp(event.location, main: mainBounds, others: otherBounds) {
            event.location = p
            CGWarpMouseCursorPosition(p)
            // Cancels the brief pointer freeze macOS applies after a warp.
            CGAssociateMouseAndMouseCursorPosition(1)
        }
        return Unmanaged.passUnretained(event)
    }, userInfo: nil)
    guard let tap else { return false }
    CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, tap, 0), .commonModes)
    CGEvent.tapEnable(tap: tap, enable: true)
    return true
}

refreshDisplays()
CGDisplayRegisterReconfigurationCallback({ _, flags, _ in
    if !flags.contains(.beginConfigurationFlag) { refreshDisplays() }
}, nil)

let prompt = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
if !AXIsProcessTrustedWithOptions(prompt) { log("waiting for Accessibility permission") }

Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { t in
    guard AXIsProcessTrusted(), startTap() else { return }
    log("active: Dock locked to main display")
    t.invalidate()
}
RunLoop.main.run()
