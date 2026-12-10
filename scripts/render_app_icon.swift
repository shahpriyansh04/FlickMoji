import AppKit

// Draws the FlickMoji app icon and writes a PNG to each supplied path.
let size = 1024
let context = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8,
                        bytesPerRow: size * 4, space: CGColorSpaceCreateDeviceRGB(),
                        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
let bounds = NSRect(x: 0, y: 0, width: size, height: size)
let ink = NSColor(srgbRed: 0.035, green: 0.055, blue: 0.09, alpha: 1)
let mint = NSColor(srgbRed: 0.30, green: 0.91, blue: 0.81, alpha: 1)
NSGradient(starting: NSColor(srgbRed: 0.08, green: 0.16, blue: 0.21, alpha: 1), ending: ink)!.draw(in: bounds, angle: -45)
let bubble = NSBezierPath(roundedRect: NSRect(x: 245, y: 250, width: 550, height: 510), xRadius: 165, yRadius: 165)
mint.setFill()
bubble.fill()
let tail = NSBezierPath()
tail.move(to: NSPoint(x: 335, y: 330))
tail.line(to: NSPoint(x: 280, y: 165))
tail.curve(to: NSPoint(x: 490, y: 280), controlPoint1: NSPoint(x: 375, y: 175), controlPoint2: NSPoint(x: 445, y: 225))
tail.close()
tail.fill()
ink.setFill()
for x in [405.0, 590.0] {
    NSBezierPath(ovalIn: NSRect(x: x, y: 535, width: 38, height: 48)).fill()
}
let smile = NSBezierPath()
smile.move(to: NSPoint(x: 403, y: 447))
smile.curve(to: NSPoint(x: 635, y: 447), controlPoint1: NSPoint(x: 452, y: 366), controlPoint2: NSPoint(x: 586, y: 366))
smile.lineWidth = 30
smile.lineCapStyle = .round
ink.setStroke()
smile.stroke()
NSColor(srgbRed: 0.72, green: 0.66, blue: 1, alpha: 1).setFill()
let star = NSBezierPath()
let points: [(Double, Double)] = [(204, 820), (224, 763), (281, 743), (224, 723), (204, 666), (184, 723), (127, 743), (184, 763)]
star.move(to: NSPoint(x: points[0].0, y: points[0].1))
for point in points.dropFirst() { star.line(to: NSPoint(x: point.0, y: point.1)) }
star.close()
star.fill()
mint.setStroke()
for (start, end) in [(NSPoint(x: 786, y: 794), NSPoint(x: 840, y: 849)),
                     (NSPoint(x: 828, y: 702), NSPoint(x: 900, y: 723))] {
    let flick = NSBezierPath()
    flick.move(to: start)
    flick.line(to: end)
    flick.lineWidth = 27
    flick.lineCapStyle = .round
    flick.stroke()
}
NSGraphicsContext.restoreGraphicsState()
let bitmap = NSBitmapImageRep(cgImage: context.makeImage()!)
let data = bitmap.representation(using: .png, properties: [:])!
for destination in CommandLine.arguments.dropFirst() {
    try data.write(to: URL(fileURLWithPath: destination))
}
