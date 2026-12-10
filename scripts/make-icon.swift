// Renders the app icon into App/Assets.xcassets/AppIcon.appiconset.
// Usage: swift scripts/make-icon.swift [preview.png]
import AppKit

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

func flamePath(scale s: CGFloat, center c: CGPoint) -> NSBezierPath {
    func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: c.x + x * s, y: c.y + y * s) }
    let path = NSBezierPath()
    path.move(to: p(0, -230))
    path.curve(to: p(152, -66), controlPoint1: p(96, -230), controlPoint2: p(152, -158))
    path.curve(to: p(48, 132), controlPoint1: p(152, 22), controlPoint2: p(84, 70))
    path.curve(to: p(10, 262), controlPoint1: p(22, 176), controlPoint2: p(12, 220))
    path.curve(to: p(-72, 96), controlPoint1: p(-4, 214), controlPoint2: p(-30, 150))
    path.curve(to: p(-152, -66), controlPoint1: p(-118, 38), controlPoint2: p(-152, 4))
    path.curve(to: p(0, -230), controlPoint1: p(-152, -158), controlPoint2: p(-96, -230))
    path.close()
    return path
}

func render(size: Int) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let k = CGFloat(size) / 1024
    let ctx = NSGraphicsContext.current!.cgContext
    ctx.scaleBy(x: k, y: k)

    // macOS icon grid: an 824-pt rounded square centred on a 1024 canvas.
    let tile = NSRect(x: 100, y: 100, width: 824, height: 824)
    let shape = NSBezierPath(roundedRect: tile, xRadius: 186, yRadius: 186)
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = color(0x000000, 0.35)
    shadow.shadowOffset = NSSize(width: 0, height: -10)
    shadow.shadowBlurRadius = 24
    shadow.set()
    color(0x17171C).setFill()
    shape.fill()
    NSGraphicsContext.restoreGraphicsState()

    NSGraphicsContext.saveGraphicsState()
    shape.addClip()
    NSGradient(colors: [color(0x2A2B33), color(0x18181D), color(0x0F0F13)], atLocations: [0, 0.55, 1], colorSpace: .deviceRGB)!.draw(in: tile, angle: -90)
    let center = CGPoint(x: 512, y: 486)
    NSGradient(colors: [color(0xFF8A3D, 0.36), color(0xFF6A2B, 0.12), color(0xFF6A2B, 0)], atLocations: [0, 0.5, 1], colorSpace: .deviceRGB)!
        .draw(fromCenter: CGPoint(x: 512, y: 470), radius: 0, toCenter: CGPoint(x: 512, y: 470), radius: 400, options: [])
    // Glass sheen across the top half.
    NSGradient(colors: [color(0xFFFFFF, 0.045), color(0xFFFFFF, 0)], atLocations: [0, 1], colorSpace: .deviceRGB)!
        .draw(in: NSRect(x: tile.minX, y: tile.midY, width: tile.width, height: tile.height / 2), angle: -90)
    NSGraphicsContext.restoreGraphicsState()

    // Thin rim light.
    let rim = NSBezierPath(roundedRect: tile.insetBy(dx: 1.5, dy: 1.5), xRadius: 184.5, yRadius: 184.5)
    rim.lineWidth = 3
    color(0xFFFFFF, 0.09).setStroke()
    rim.stroke()

    let outer = flamePath(scale: 1.08, center: center)
    NSGraphicsContext.saveGraphicsState()
    let bloom = NSShadow()
    bloom.shadowColor = color(0xFF7A2F, 0.5)
    bloom.shadowBlurRadius = 70
    bloom.shadowOffset = .zero
    bloom.set()
    color(0xFF8A3D).setFill()
    outer.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGraphicsContext.saveGraphicsState()
    outer.addClip()
    NSGradient(colors: [color(0x2F7BFF), color(0x7DB6FF), color(0xD9E9FF), color(0xFFEFD0), color(0xFFB347), color(0xFF7A2F), color(0xEE4B2B)],
               atLocations: [0, 0.08, 0.17, 0.28, 0.47, 0.73, 1], colorSpace: .deviceRGB)!
        .draw(in: outer.bounds, angle: 90)
    NSGraphicsContext.restoreGraphicsState()

    let inner = flamePath(scale: 0.5, center: CGPoint(x: center.x, y: center.y - 126))
    NSGraphicsContext.saveGraphicsState()
    inner.addClip()
    NSGradient(colors: [color(0xBFE0FF), color(0xFFFFFF), color(0xFFF1C9)], atLocations: [0, 0.35, 1], colorSpace: .deviceRGB)!
        .draw(in: inner.bounds, angle: 90)
    NSGraphicsContext.restoreGraphicsState()

    NSGraphicsContext.restoreGraphicsState()
    return rep
}

let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
let set = root.appendingPathComponent("App/Assets.xcassets/AppIcon.appiconset")
try FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)

var images: [[String: String]] = []
for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let name = "icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"
        try render(size: points * scale).representation(using: .png, properties: [:])!.write(to: set.appendingPathComponent(name))
        images.append(["idiom": "mac", "size": "\(points)x\(points)", "scale": "\(scale)x", "filename": name])
    }
}
let contents: [String: Any] = ["images": images, "info": ["version": 1, "author": "xcode"]]
try JSONSerialization.data(withJSONObject: contents, options: [.prettyPrinted, .sortedKeys]).write(to: set.appendingPathComponent("Contents.json"))
try #"{"info":{"version":1,"author":"xcode"}}"#.write(to: root.appendingPathComponent("App/Assets.xcassets/Contents.json"), atomically: true, encoding: .utf8)
if CommandLine.arguments.count > 1 {
    try render(size: 1024).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
}
print("Wrote \(images.count) icon images")
