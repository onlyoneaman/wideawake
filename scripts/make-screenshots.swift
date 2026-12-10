// Composes Mac App Store screenshots (2880x1800) from raw window captures.
// Usage: swift scripts/make-screenshots.swift <out-dir> <menu.png> <triggers.png> <general.png>
import AppKit

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

struct Slide {
    let headline: String
    let body: String
    let image: String
    let crop: CGFloat?
    let height: CGFloat
}

let args = CommandLine.arguments
let out = URL(fileURLWithPath: args[1])
let slides = [
    Slide(headline: "Keeps your Mac\nawake, then lets\nit sleep.",
          body: "One click in the menu bar. 15 minutes to 8 hours, until a time, or until you turn it off.",
          image: args[2], crop: nil, height: 1560),
    Slide(headline: "Turns itself on\nwhen you need it.",
          body: "Triggers keep the Mac awake while an app is open, during work hours or while a drive is connected.",
          image: args[3], crop: 332, height: 940),
    Slide(headline: "Lets go when\nit should.",
          body: "Every session ends at a battery level you pick. You choose what happens when the screen locks.",
          image: args[4], crop: nil, height: 1480),
]

/// A cropped window keeps its rounded look by getting rounded bottom corners too.
func roundedBottom(_ image: CGImage, radius: CGFloat) -> CGImage {
    let width = image.width, height = image.height
    let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let rect = CGRect(x: 0, y: 0, width: width, height: height)
    let path = CGMutablePath()
    path.move(to: CGPoint(x: 0, y: rect.maxY))
    path.addLine(to: CGPoint(x: 0, y: radius))
    path.addQuadCurve(to: CGPoint(x: radius, y: 0), control: .zero)
    path.addLine(to: CGPoint(x: rect.maxX - radius, y: 0))
    path.addQuadCurve(to: CGPoint(x: rect.maxX, y: radius), control: CGPoint(x: rect.maxX, y: 0))
    path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
    path.closeSubpath()
    context.addPath(path)
    context.clip()
    context.draw(image, in: rect)
    return context.makeImage()!
}

let size = NSSize(width: 2880, height: 1800)
for (index, slide) in slides.enumerated() {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width), pixelsHigh: Int(size.height), bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let canvas = NSRect(origin: .zero, size: size)
    NSGradient(colors: [color(0x1E2856), color(0x10153A), color(0x080B1F)], atLocations: [0, 0.5, 1], colorSpace: .deviceRGB)!.draw(in: canvas, angle: -70)
    NSGradient(colors: [color(0xFFA63F, 0.22), color(0xFFA63F, 0)], atLocations: [0, 1], colorSpace: .deviceRGB)!
        .draw(fromCenter: CGPoint(x: 2050, y: 900), radius: 0, toCenter: CGPoint(x: 2050, y: 900), radius: 1100, options: [])

    let paragraph = NSMutableParagraphStyle()
    paragraph.lineSpacing = 6
    let headline = NSAttributedString(string: slide.headline, attributes: [
        .font: NSFont.systemFont(ofSize: 124, weight: .bold), .foregroundColor: NSColor.white, .paragraphStyle: paragraph, .kern: -2,
    ])
    let body = NSAttributedString(string: slide.body, attributes: [
        .font: NSFont.systemFont(ofSize: 50, weight: .regular), .foregroundColor: color(0xB9C1E2), .paragraphStyle: paragraph,
    ])
    let textWidth: CGFloat = 1120
    let headlineRect = headline.boundingRect(with: NSSize(width: textWidth, height: 1000), options: [.usesLineFragmentOrigin])
    let bodyRect = body.boundingRect(with: NSSize(width: textWidth, height: 1000), options: [.usesLineFragmentOrigin])
    let blockHeight = headlineRect.height + 60 + bodyRect.height
    let top = (size.height + blockHeight) / 2
    headline.draw(with: NSRect(x: 220, y: top - headlineRect.height, width: textWidth, height: headlineRect.height), options: [.usesLineFragmentOrigin])
    body.draw(with: NSRect(x: 220, y: top - headlineRect.height - 60 - bodyRect.height, width: textWidth, height: bodyRect.height), options: [.usesLineFragmentOrigin])

    guard var image = NSImage(contentsOfFile: slide.image)?.cgImage(forProposedRect: nil, context: nil, hints: nil) else { fatalError("can't read \(slide.image)") }
    if let crop = slide.crop { image = roundedBottom(image.cropping(to: CGRect(x: 0, y: 0, width: image.width, height: Int(crop) * 2))!, radius: 40) }
    var drawSize = NSSize(width: CGFloat(image.width) * slide.height / CGFloat(image.height), height: slide.height)
    if drawSize.width > 1380 {
        drawSize = NSSize(width: 1380, height: drawSize.height * 1380 / drawSize.width)
    }
    let origin = CGPoint(x: 2060 - drawSize.width / 2, y: (size.height - drawSize.height) / 2)
    let shadow = NSShadow()
    shadow.shadowColor = color(0x000000, 0.55)
    shadow.shadowBlurRadius = 80
    shadow.shadowOffset = NSSize(width: 0, height: -30)
    shadow.set()
    NSImage(cgImage: image, size: drawSize).draw(in: NSRect(origin: origin, size: drawSize))
    NSGraphicsContext.restoreGraphicsState()

    // App Store Connect rejects screenshots with an alpha channel, so flatten onto opaque RGB.
    let opaque = CGContext(data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8, bytesPerRow: 0,
                           space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    opaque.draw(rep.cgImage!, in: CGRect(origin: .zero, size: size))
    let url = out.appendingPathComponent("wideawake-\(index + 1).png")
    let destination = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil)!
    CGImageDestinationAddImage(destination, opaque.makeImage()!, nil)
    CGImageDestinationFinalize(destination)
    print(url.path)
}
