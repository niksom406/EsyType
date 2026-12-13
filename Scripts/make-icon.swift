// Draws the EsyType app icon, the same design as EsyType for Windows (its scripts/make-icons.py, variant B), and
// writes Resources/AppIcon.icns. Usage: swift Scripts/make-icon.swift   (run from the project root)
import AppKit

func rgb(_ hex: Int, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

/// Bars as Windows draws them on its full tile, in tile units (1 = the tile's width): (x, width, height, opacity).
/// Each size is drawn for its own size: five thick bars on whole pixels at 24 px and below, nine bars up to 48 px,
/// fifteen thin bars fading towards the edges above that.
func bars(tile: CGFloat) -> [(CGFloat, CGFloat, CGFloat, CGFloat)] {
    if tile <= 24 {
        let w: CGFloat = tile <= 16 ? 2 : 3, pitch: CGFloat = tile <= 16 ? 3 : 4
        let x0 = ((tile - (4 * pitch + w)) / 2).rounded(.down)
        return [0.30, 0.50, 0.66, 0.50, 0.30].enumerated().map { i, h in
            ((x0 + CGFloat(i) * pitch) / tile, w / tile, max(w, (h * tile).rounded()) / tile, 1)
        }
    }
    if tile <= 48 {
        return [208, 288, 424, 570, 636, 570, 424, 288, 208].enumerated().map { i, h in
            ((512 - 27 + CGFloat(i - 4) * 88) / 1024, 54 / 1024, CGFloat(h) / 1024, 1)
        }
    }
    return (0..<15).map { i in
        let env = cos(CGFloat(i - 7) / 7 * .pi / 2)
        return ((512 - 15 + CGFloat(i - 7) * 52) / 1024, 30 / 1024, (180 + 480 * env) / 1024, 0.35 + 0.65 * env)
    }
}

func drawIcon(pixels: Int) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                               bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let s = CGFloat(pixels) / 1024 // Apple's 1024 icon grid: the tile is 824 wide with a 100 margin
    let origin = (100 * s).rounded(), side = CGFloat(pixels) - 2 * origin

    // Windows' tile: black, corners 22% of its side.
    NSColor.black.setFill()
    NSBezierPath(roundedRect: NSRect(x: origin, y: origin, width: side, height: side), xRadius: side * 0.22, yRadius: side * 0.22).fill()

    // The recording pill's colours along the bar field: amber at the top, white 55% down, blue at the bottom.
    let spec = bars(tile: side)
    let tallest = spec.map(\.2).max()! * side
    let field = NSRect(x: origin, y: origin + (side - tallest) / 2, width: side, height: tallest)
    let gradient = NSGradient(colors: [rgb(0x27669A), .white, rgb(0xDFA164)], atLocations: [0, 0.45, 1], colorSpace: .sRGB)!
    let context = NSGraphicsContext.current!.cgContext
    for (x, w, h, opacity) in spec {
        var rect = NSRect(x: origin + x * side, y: origin + (side - h * side) / 2, width: w * side, height: h * side)
        if side <= 24 { rect.origin.y = rect.origin.y.rounded() }
        NSGraphicsContext.saveGraphicsState()
        context.setAlpha(opacity)
        NSBezierPath(roundedRect: rect, xRadius: rect.width / 2, yRadius: rect.width / 2).addClip()
        gradient.draw(in: field, angle: 90)
        NSGraphicsContext.restoreGraphicsState()
    }

    NSGraphicsContext.restoreGraphicsState()
    return rep
}

let iconset = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("AppIcon.iconset")
try? FileManager.default.removeItem(at: iconset)
try! FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let name = scale == 1 ? "icon_\(size)x\(size).png" : "icon_\(size)x\(size)@2x.png"
        let png = drawIcon(pixels: size * scale).representation(using: .png, properties: [:])!
        try! png.write(to: iconset.appendingPathComponent(name))
    }
}
let iconutil = Process()
iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", iconset.path, "-o", "Resources/AppIcon.icns"]
try! iconutil.run()
iconutil.waitUntilExit()
precondition(iconutil.terminationStatus == 0, "iconutil failed")
print("Wrote Resources/AppIcon.icns")
