import AppKit
import Foundation

let folder = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let pixels = size * scale
        let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        let graphics = NSGraphicsContext(bitmapImageRep: bitmap)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = graphics
        let z = CGFloat(pixels) / 1024
        graphics.cgContext.scaleBy(x: z, y: z)
        let plate = NSBezierPath(
            roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 192, yRadius: 192)
        let shadow = NSShadow()
        shadow.shadowOffset = NSSize(width: 0, height: -16 * z)
        shadow.shadowBlurRadius = 21 * z
        shadow.shadowColor = .black.withAlphaComponent(0.32)
        NSGraphicsContext.saveGraphicsState()
        shadow.set()
        NSColor.black.setFill()
        plate.fill()
        NSGraphicsContext.restoreGraphicsState()
        NSGradient(
            starting: NSColor(srgbRed: 0.20, green: 0.24, blue: 0.37, alpha: 1),
            ending: NSColor(srgbRed: 0.08, green: 0.09, blue: 0.14, alpha: 1))!.draw(in: plate, angle: -90)
        NSColor.white.withAlphaComponent(0.2).setStroke()
        plate.lineWidth = 6
        plate.stroke()
        let line = NSBezierPath()
        line.move(to: NSPoint(x: 210, y: 505))
        for (x, y) in [(346, 505), (455, 720), (538, 320), (625, 505), (809, 505)] {
            line.line(to: NSPoint(x: x, y: y))
        }
        line.lineCapStyle = .round
        line.lineJoinStyle = .round
        line.lineWidth = 75
        NSColor(srgbRed: 0.65, green: 0.9, blue: 0.5, alpha: 1).setStroke()
        line.stroke()
        NSGraphicsContext.restoreGraphicsState()
        let file = "icon_\(size)x\(size)" + (scale == 2 ? "@2x" : "") + ".png"
        try bitmap.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent(file))
    }
}
