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
