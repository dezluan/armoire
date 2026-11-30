// Draws the Claudet icon: a little terracotta closet with its doors open,
// shelves stocked with colourful app tiles.
// Usage: swift make-icon.swift <out.iconset> [preview.png]
import AppKit

let args = CommandLine.arguments
let outDir = args[1]
try? FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)

func hex(_ v: UInt32, _ a: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((v >> 16) & 0xff) / 255, green: CGFloat((v >> 8) & 0xff) / 255,
            blue: CGFloat(v & 0xff) / 255, alpha: a)
}

let terracotta = hex(0xD97757), terracottaDark = hex(0xB95C3E), terracottaLight = hex(0xE8906F)
let interior = hex(0x3B2B24), cream = hex(0xFBF5EC)

func poly(_ pts: [(CGFloat, CGFloat)], _ s: CGFloat) -> NSBezierPath {
    let p = NSBezierPath()
    p.move(to: NSPoint(x: pts[0].0 * s, y: pts[0].1 * s))
    for q in pts.dropFirst() { p.line(to: NSPoint(x: q.0 * s, y: q.1 * s)) }
    p.close(); p.lineJoinStyle = .round
    return p
}
func rr(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat, _ s: CGFloat) -> NSBezierPath {
    NSBezierPath(roundedRect: NSRect(x: x * s, y: y * s, width: w * s, height: h * s), xRadius: r * s, yRadius: r * s)
}

func render(_ px: Int) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let s = CGFloat(px)

    // macOS-style tile: 824/1024 body with soft drop shadow
    let inset: CGFloat = 100 / 1024, side = 1 - 2 * inset
    let tile = rr(inset, inset + 0.01, side, side, side * 0.225, s)
    NSGraphicsContext.saveGraphicsState()
    let sh = NSShadow(); sh.shadowColor = NSColor(white: 0, alpha: 0.28)
    sh.shadowBlurRadius = s * 0.025; sh.shadowOffset = NSSize(width: 0, height: -s * 0.012); sh.set()
    hex(0xF3E9DC).setFill(); tile.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGradient(starting: hex(0xFAF3EA), ending: hex(0xEADCC8))!.draw(in: tile, angle: -90)

    // floor shadow under the closet
    hex(0x7A4A35, 0.18).setFill()
    NSBezierPath(ovalIn: NSRect(x: 0.22 * s, y: 0.165 * s, width: 0.56 * s, height: 0.06 * s)).fill()

    // feet
    terracottaDark.setFill()
    rr(0.335, 0.185, 0.06, 0.05, 0.015, s).fill()
    rr(0.605, 0.185, 0.06, 0.05, 0.015, s).fill()

    // carcass + crown
    terracotta.setFill(); rr(0.30, 0.215, 0.40, 0.53, 0.03, s).fill()
    terracottaDark.setFill(); rr(0.275, 0.725, 0.45, 0.065, 0.025, s).fill()

    // interior
    interior.setFill(); rr(0.325, 0.245, 0.35, 0.465, 0.015, s).fill()
    // shelf boards
    terracottaLight.setFill()
    rr(0.325, 0.395, 0.35, 0.022, 0.006, s).fill()
    rr(0.325, 0.553, 0.35, 0.022, 0.006, s).fill()

    // app tiles on the shelves (bottom → top)
    let tw: CGFloat = 0.088, r: CGFloat = 0.022
    let rows: [(CGFloat, [NSColor])] = [
        (0.275, [hex(0x8FB3C9), hex(0xE3B65B), hex(0xA8B89A)]),
        (0.432, [cream, hex(0xE7A1B0), hex(0x8FB3C9)]),
        (0.590, [hex(0xA8B89A), cream, hex(0xE3B65B)]),
    ]
    for (y, colors) in rows {
        for (i, c) in colors.enumerated() {
            c.setFill(); rr(0.343 + CGFloat(i) * 0.112, y, tw, tw, r, s).fill()
        }
    }

    // open doors, swung outward (outer edge taller for a touch of perspective)
    let left = poly([(0.30, 0.225), (0.30, 0.735), (0.175, 0.775), (0.175, 0.185)], s)
    let right = poly([(0.70, 0.225), (0.70, 0.735), (0.825, 0.775), (0.825, 0.185)], s)
    NSGradient(starting: terracottaLight, ending: terracotta)!.draw(in: left, angle: 0)
    NSGradient(starting: terracotta, ending: terracottaLight)!.draw(in: right, angle: 0)
    // door panels
    hex(0xFFFFFF, 0.16).setFill()
    poly([(0.282, 0.27), (0.282, 0.69), (0.193, 0.72), (0.193, 0.24)], s).fill()
    poly([(0.718, 0.27), (0.718, 0.69), (0.807, 0.72), (0.807, 0.24)], s).fill()
    // knobs
    cream.setFill()
    NSBezierPath(ovalIn: NSRect(x: 0.197 * s, y: 0.46 * s, width: 0.032 * s, height: 0.032 * s)).fill()
    NSBezierPath(ovalIn: NSRect(x: 0.771 * s, y: 0.46 * s, width: 0.032 * s, height: 0.032 * s)).fill()

    NSGraphicsContext.restoreGraphicsState()
    return rep
}

for size in [16, 32, 128, 256, 512] {
    try! render(size).representation(using: .png, properties: [:])!
        .write(to: URL(fileURLWithPath: "\(outDir)/icon_\(size)x\(size).png"))
    try! render(size * 2).representation(using: .png, properties: [:])!
        .write(to: URL(fileURLWithPath: "\(outDir)/icon_\(size)x\(size)@2x.png"))
}
if args.count > 2 {
    try! render(1024).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: args[2]))
}
