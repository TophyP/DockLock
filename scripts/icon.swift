// Draws the app icon: a screen with a Dock and a padlock. Usage: icon <output.iconset>
import AppKit

func draw(_ px: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    NSGraphicsContext.current!.cgContext.scaleBy(x: CGFloat(px) / 1024, y: CGFloat(px) / 1024)
    func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> NSBezierPath {
        NSBezierPath(roundedRect: NSRect(x: x, y: y, width: w, height: h), xRadius: r, yRadius: r)
    }
    NSGradient(starting: NSColor(red: 0.20, green: 0.25, blue: 0.62, alpha: 1),
               ending: NSColor(red: 0.25, green: 0.60, blue: 0.95, alpha: 1))!
        .draw(in: box(100, 100, 824, 824, 185), angle: 90)
    NSColor.white.withAlphaComponent(0.3).setFill()
    box(200, 185, 624, 150, 45).fill()
    NSColor.white.setFill()
    for i in 0..<4 { box(235 + CGFloat(i) * 148, 210, 110, 100, 26).fill() }
    box(362, 420, 300, 230, 45).fill()
    let shackle = NSBezierPath()
    shackle.move(to: NSPoint(x: 422, y: 640))
    shackle.line(to: NSPoint(x: 422, y: 710))
    shackle.appendArc(withCenter: NSPoint(x: 512, y: 710), radius: 90, startAngle: 180, endAngle: 0, clockwise: true)
    shackle.line(to: NSPoint(x: 602, y: 640))
    shackle.lineWidth = 50
    NSColor.white.setStroke()
    shackle.stroke()
    return rep.representation(using: .png, properties: [:])!
}

let out = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
for size in [16, 32, 128, 256, 512] {
    try draw(size).write(to: out.appendingPathComponent("icon_\(size)x\(size).png"))
    try draw(size * 2).write(to: out.appendingPathComponent("icon_\(size)x\(size)@2x.png"))
}
