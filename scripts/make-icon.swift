// Draws the app icon and writes an .iconset folder: swift make-icon.swift <output.iconset>
import AppKit

let output = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)

func png(pixels: Int) -> Data {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
                                  samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                  bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    let unit = CGFloat(pixels) / 1024
    func box(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, radius: CGFloat) -> NSBezierPath {
        NSBezierPath(roundedRect: NSRect(x: x * unit, y: y * unit, width: width * unit, height: height * unit),
                     xRadius: radius * unit, yRadius: radius * unit)
    }
    let background = NSGradient(starting: NSColor(srgbRed: 0.05, green: 0.45, blue: 0.62, alpha: 1),
                                ending: NSColor(srgbRed: 0.20, green: 0.78, blue: 0.74, alpha: 1))!
    background.draw(in: box(100, 100, 824, 824, radius: 185), angle: 60)
    NSColor.white.setFill()
    box(236, 292, 262, 440, radius: 44).fill()
    // Three shrinking bars: a window leaving a trail of wind.
    NSColor.white.withAlphaComponent(0.85).setFill()
    box(542, 620, 246, 112, radius: 44).fill()
    NSColor.white.withAlphaComponent(0.6).setFill()
    box(542, 456, 190, 112, radius: 44).fill()
    NSColor.white.withAlphaComponent(0.4).setFill()
    box(542, 292, 134, 112, radius: 44).fill()
    NSGraphicsContext.restoreGraphicsState()
    return bitmap.representation(using: .png, properties: [:])!
}

for size in [16, 32, 128, 256, 512] {
    try png(pixels: size).write(to: output.appendingPathComponent("icon_\(size)x\(size).png"))
    try png(pixels: size * 2).write(to: output.appendingPathComponent("icon_\(size)x\(size)@2x.png"))
}
