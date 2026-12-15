// Generates the iDracPaste app icon (clipboard + keyboard) as an .iconset folder.
// Usage: swift tools/make-icon.swift <output.iconset>   (normally run via tools/make-icon.sh)
import AppKit

let canvas: CGFloat = 1024

func rgb(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

func roundedRect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> NSBezierPath {
    NSBezierPath(roundedRect: NSRect(x: x, y: y, width: w, height: h), xRadius: r, yRadius: r)
}

func withShadow(_ blur: CGFloat, _ dy: CGFloat, _ alpha: CGFloat, _ draw: () -> Void) {
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowBlurRadius = blur
    shadow.shadowOffset = NSSize(width: 0, height: dy)
    shadow.shadowColor = NSColor.black.withAlphaComponent(alpha)
    shadow.set()
    draw()
    NSGraphicsContext.restoreGraphicsState()
}

/// Draws the icon in a 1024×1024 coordinate space (origin bottom-left).
func drawIcon() {
    // Background tile (macOS icon grid: 824×824 body centred in 1024).
    let body = roundedRect(100, 100, 824, 824, 185)
    withShadow(24, -12, 0.30) {
        rgb(0x2B59C3).setFill()
        body.fill()
    }
    NSGradient(colors: [rgb(0x4F9BFF), rgb(0x2547B8)])!.draw(in: body, angle: -60)

    // Clipboard board.
    withShadow(18, -8, 0.25) {
        rgb(0xD9A066).setFill()
        roundedRect(322, 360, 380, 500, 44).fill()
    }
    // Paper.
    rgb(0xFFFFFF).setFill()
    roundedRect(352, 392, 320, 410, 18).fill()
    // Text lines on paper.
    rgb(0xC3CBD9).setFill()
    for (i, width) in [230, 190, 250, 160].enumerated() {
        roundedRect(388, 730 - CGFloat(i) * 52, CGFloat(width), 24, 12).fill()
    }
    // Clip.
    withShadow(8, -4, 0.25) {
        rgb(0x4B5563).setFill()
        roundedRect(432, 806, 160, 74, 24).fill()
    }
    rgb(0xD9A066).setFill()
    NSBezierPath(ovalIn: NSRect(x: 497, y: 840, width: 30, height: 30)).fill()

    // Keyboard.
    withShadow(26, -10, 0.40) {
        rgb(0x1F2937).setFill()
        roundedRect(202, 168, 620, 262, 46).fill()
    }
    NSGradient(colors: [rgb(0x374151), rgb(0x1F2937)])!.draw(in: roundedRect(202, 168, 620, 262, 46), angle: -90)

    let key: CGFloat = 66, gap: CGFloat = 12
    let rowWidth = 7 * key + 6 * gap
    let startX = 202 + (620 - rowWidth) / 2
    for (row, y) in [CGFloat(340), 266].enumerated() {
        for col in 0..<7 {
            let highlighted = row == 1 && col == 3   // the "paste" key
            (highlighted ? rgb(0xFFB020) : rgb(0xE5E7EB)).setFill()
            roundedRect(startX + CGFloat(col) * (key + gap), y, key, 58, 12).fill()
        }
    }
    // Bottom row: two small keys and a space bar.
    rgb(0xE5E7EB).setFill()
    roundedRect(startX, 192, key, 58, 12).fill()
    roundedRect(startX + key + gap, 192, rowWidth - 2 * (key + gap), 58, 12).fill()
    roundedRect(startX + rowWidth - key, 192, key, 58, 12).fill()
}

func renderPNG(size: Int, to url: URL) throws {
    guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
                                     bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                     colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else {
        throw NSError(domain: "icon", code: 1)
    }
    rep.size = NSSize(width: size, height: size)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    NSGraphicsContext.current?.imageInterpolation = .high
    let scale = CGFloat(size) / canvas
    let transform = NSAffineTransform()
    transform.scale(by: scale)
    transform.concat()
    drawIcon()
    NSGraphicsContext.restoreGraphicsState()
    guard let png = rep.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "icon", code: 2)
    }
    try png.write(to: url)
}

let args = CommandLine.arguments
guard args.count == 2 else {
    FileHandle.standardError.write("usage: swift make-icon.swift <output.iconset>\n".data(using: .utf8)!)
    exit(1)
}
let out = URL(fileURLWithPath: args[1])
try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
for base in [16, 32, 128, 256, 512] {
    try renderPNG(size: base, to: out.appendingPathComponent("icon_\(base)x\(base).png"))
    try renderPNG(size: base * 2, to: out.appendingPathComponent("icon_\(base)x\(base)@2x.png"))
}
print("Wrote \(out.path)")
