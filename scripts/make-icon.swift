// Renders the app icon in all sizes: swift make-icon.swift <icon.svg> <output.iconset>
import AppKit

let output = URL(fileURLWithPath: CommandLine.arguments[2])
guard let icon = NSImage(contentsOfFile: CommandLine.arguments[1]), icon.isValid else {
    fatalError("cannot read \(CommandLine.arguments[1])")
}
try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)

func png(pixels: Int) -> Data {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
                                  samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                  bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    icon.draw(in: NSRect(x: 0, y: 0, width: pixels, height: pixels))
    NSGraphicsContext.restoreGraphicsState()
    return bitmap.representation(using: .png, properties: [:])!
}

for size in [16, 32, 128, 256, 512] {
    try png(pixels: size).write(to: output.appendingPathComponent("icon_\(size)x\(size).png"))
    try png(pixels: size * 2).write(to: output.appendingPathComponent("icon_\(size)x\(size)@2x.png"))
}
