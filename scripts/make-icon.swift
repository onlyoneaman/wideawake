// Renders the app icon into App/Assets.xcassets/AppIcon.appiconset.
// Usage: swift scripts/make-icon.swift [preview.png]
import AppKit

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

func eyePath(center c: CGPoint, width w: CGFloat, height h: CGFloat) -> NSBezierPath {
    let left = CGPoint(x: c.x - w / 2, y: c.y)
    let right = CGPoint(x: c.x + w / 2, y: c.y)
    let path = NSBezierPath()
    path.move(to: left)
    path.curve(to: right, controlPoint1: CGPoint(x: c.x - w * 0.24, y: c.y + h * 0.62), controlPoint2: CGPoint(x: c.x + w * 0.24, y: c.y + h * 0.62))
    path.curve(to: left, controlPoint1: CGPoint(x: c.x + w * 0.24, y: c.y - h * 0.62), controlPoint2: CGPoint(x: c.x - w * 0.24, y: c.y - h * 0.62))
    path.close()
    return path
}

func circle(_ c: CGPoint, _ r: CGFloat) -> NSBezierPath {
    NSBezierPath(ovalIn: NSRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
}

func render(size: Int) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let k = CGFloat(size) / 1024
    NSGraphicsContext.current!.cgContext.scaleBy(x: k, y: k)

    // macOS icon grid: an 824-pt rounded square centred on a 1024 canvas.
    let tile = NSRect(x: 100, y: 100, width: 824, height: 824)
    let shape = NSBezierPath(roundedRect: tile, xRadius: 186, yRadius: 186)
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = color(0x000000, 0.35)
    shadow.shadowOffset = NSSize(width: 0, height: -10)
    shadow.shadowBlurRadius = 24
    shadow.set()
    color(0x101531).setFill()
    shape.fill()
    NSGraphicsContext.restoreGraphicsState()

    let center = CGPoint(x: 512, y: 512)
    NSGraphicsContext.saveGraphicsState()
    shape.addClip()
    NSGradient(colors: [color(0x2B3A72), color(0x161D42), color(0x0B0F24)], atLocations: [0, 0.55, 1], colorSpace: .deviceRGB)!.draw(in: tile, angle: -90)
    NSGradient(colors: [color(0xFFB347, 0.30), color(0xFF8A3D, 0.08), color(0xFF8A3D, 0)], atLocations: [0, 0.5, 1], colorSpace: .deviceRGB)!
        .draw(fromCenter: center, radius: 0, toCenter: center, radius: 420, options: [])
    NSGradient(colors: [color(0xFFFFFF, 0.05), color(0xFFFFFF, 0)], atLocations: [0, 1], colorSpace: .deviceRGB)!
        .draw(in: NSRect(x: tile.minX, y: tile.midY, width: tile.width, height: tile.height / 2), angle: -90)
    NSGraphicsContext.restoreGraphicsState()

    let rim = NSBezierPath(roundedRect: tile.insetBy(dx: 1.5, dy: 1.5), xRadius: 184.5, yRadius: 184.5)
    rim.lineWidth = 3
    color(0xFFFFFF, 0.10).setStroke()
    rim.stroke()

    // The eye, wide open.
    let eye = eyePath(center: center, width: 620, height: 400)
    NSGraphicsContext.saveGraphicsState()
    let glow = NSShadow()
    glow.shadowColor = color(0xFFC46B, 0.45)
    glow.shadowBlurRadius = 60
    glow.shadowOffset = .zero
    glow.set()
    color(0xF7F3EA).setFill()
    eye.fill()
    NSGraphicsContext.restoreGraphicsState()

    NSGraphicsContext.saveGraphicsState()
    eye.addClip()
    NSGradient(colors: [color(0xFFFFFF), color(0xEFEAE0)], atLocations: [0, 1], colorSpace: .deviceRGB)!.draw(in: eye.bounds, angle: -90)
    let iris = circle(center, 136)
    NSGradient(colors: [color(0xFFD884), color(0xFFA63F), color(0xE5631F)], atLocations: [0, 0.6, 1], colorSpace: .deviceRGB)!
        .draw(in: iris, relativeCenterPosition: NSPoint(x: 0, y: 0.25))
    color(0xA8441A, 0.35).setStroke()
    iris.lineWidth = 6
    iris.stroke()
    color(0x17120E).setFill()
    circle(center, 58).fill()
    color(0xFFFFFF, 0.95).setFill()
    circle(CGPoint(x: center.x + 46, y: center.y + 50), 24).fill()
    // The upper lid casts a soft shadow onto the eye.
    NSGradient(colors: [color(0x2A2140, 0.24), color(0x2A2140, 0.08), color(0x2A2140, 0)], atLocations: [0, 0.45, 1], colorSpace: .deviceRGB)!
        .draw(in: NSRect(x: eye.bounds.minX, y: eye.bounds.maxY - 230, width: eye.bounds.width, height: 230), angle: -90)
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
