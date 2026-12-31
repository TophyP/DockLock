// DockLock: keeps the macOS Dock on the main display by stopping the pointer
// just short of the exposed bottom edge of every other display.
import ApplicationServices
import Foundation

let margin: CGFloat = 4

/// Returns the corrected pointer position, or nil if the pointer may stay put.
func clamp(_ p: CGPoint, main: CGRect, others: [CGRect]) -> CGPoint? {
    guard !main.contains(p),
          let screen = others.first(where: { $0.contains(p) }),
          p.y > screen.maxY - margin else { return nil }
    // Where another display sits directly below, the edge is a passage: leave it open.
    let below = CGPoint(x: p.x, y: screen.maxY + 1)
    if main.contains(below) || others.contains(where: { $0.contains(below) }) { return nil }
    return CGPoint(x: p.x, y: screen.maxY - margin)
}

func selfTest() -> Bool {
    let main = CGRect(x: 0, y: 0, width: 1512, height: 982)
    let above = CGRect(x: -244, y: -1080, width: 1920, height: 1080)
    let right = CGRect(x: 1512, y: 0, width: 1920, height: 1080)
    let cases: [(String, CGPoint, [CGRect], CGPoint?)] = [
        ("left overhang blocked", CGPoint(x: -100, y: -1), [above], CGPoint(x: -100, y: -4)),
        ("right overhang blocked", CGPoint(x: 1600, y: -0.5), [above], CGPoint(x: 1600, y: -4)),
        ("passage to main open", CGPoint(x: 700, y: -1), [above], nil),
        ("middle of other display free", CGPoint(x: -100, y: -500), [above], nil),
        ("main display bottom free", CGPoint(x: 700, y: 981), [above], nil),
        ("side-by-side blocked", CGPoint(x: 2000, y: 1079), [right], CGPoint(x: 2000, y: 1076)),
        ("single display free", CGPoint(x: 700, y: 981), [], nil),
    ]
    var ok = true
    for (name, p, others, want) in cases {
        let pass = clamp(p, main: main, others: others) == want
        print(pass ? "PASS" : "FAIL", name)
        ok = ok && pass
    }
    return ok
}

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
