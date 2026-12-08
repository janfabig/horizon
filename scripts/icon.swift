// Draws the app icon: a sun half risen over a horizon, on a light plate. Run with `make icon`.
import AppKit

let paper = NSColor(srgbRed: 0.90, green: 0.91, blue: 0.93, alpha: 1)
let yellow = NSColor(srgbRed: 1, green: 0.84, blue: 0.04, alpha: 1)
let orange = NSColor(srgbRed: 1, green: 0.58, blue: 0.04, alpha: 1)
let ink = NSColor(srgbRed: 0.17, green: 0.17, blue: 0.18, alpha: 1)

/// Draws on a 1024 by 1024 canvas with the origin at the top left.
func draw() {
    let plate = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 185, yRadius: 185)
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.3)
    shadow.shadowBlurRadius = 24
    shadow.shadowOffset = NSSize(width: 0, height: -10)
    shadow.set()
    paper.setFill()
    plate.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGradient(starting: .white, ending: paper)!.draw(in: plate, angle: 90)

    // The sun: only the part above the horizon shows.
    let horizon: CGFloat = 590
    NSGraphicsContext.saveGraphicsState()
    NSBezierPath(rect: NSRect(x: 0, y: 0, width: 1024, height: horizon - 22)).addClip()
    let sun = NSBezierPath(ovalIn: NSRect(x: 512 - 185, y: horizon - 185, width: 370, height: 370))
    NSGradient(starting: yellow, ending: orange)!.draw(in: sun, angle: 90)
    NSGraphicsContext.restoreGraphicsState()

    // The horizon, and its reflection fading out below.
    for (y, width, alpha) in [(horizon, 560, 1.0), (horizon + 70, 380, 0.5), (horizon + 140, 200, 0.25)] as [(CGFloat, CGFloat, CGFloat)] {
        ink.withAlphaComponent(alpha).setFill()
        NSBezierPath(roundedRect: NSRect(x: 512 - width / 2, y: y, width: width, height: 26), xRadius: 13, yRadius: 13).fill()
    }
}

let folder = URL(fileURLWithPath: CommandLine.arguments[1])
try? FileManager.default.removeItem(at: folder)
try! FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let pixels = points * scale
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
                                   samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        let flip = NSAffineTransform()
        flip.translateX(by: 0, yBy: CGFloat(pixels))
        flip.scaleX(by: CGFloat(pixels) / 1024, yBy: -CGFloat(pixels) / 1024)
        flip.concat()
        draw()
        NSGraphicsContext.restoreGraphicsState()
        let name = scale == 1 ? "icon_\(points)x\(points).png" : "icon_\(points)x\(points)@2x.png"
        try! rep.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent(name))
    }
}
