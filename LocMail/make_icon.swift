// Vẽ icon app: nền gradient tối, khay thư + phong bì.
import AppKit
let out = CommandLine.arguments[1]
func render(_ px: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                               bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let s = CGFloat(px)
    let inset = s * 0.1
    let rect = NSRect(x: inset, y: inset, width: s - 2*inset, height: s - 2*inset)
    let path = NSBezierPath(roundedRect: rect, xRadius: rect.width * 0.225, yRadius: rect.width * 0.225)
    NSGradient(colors: [NSColor(calibratedRed: 0.09, green: 0.11, blue: 0.13, alpha: 1),
                        NSColor(calibratedRed: 0.16, green: 0.42, blue: 0.27, alpha: 1)])!.draw(in: path, angle: -60)
    if let sym = NSImage(systemSymbolName: "tray.full.fill", accessibilityDescription: nil)?
        .withSymbolConfiguration(.init(pointSize: rect.width * 0.42, weight: .bold)
            .applying(.init(paletteColors: [.white]))) {
        let sz = sym.size
        sym.draw(in: NSRect(x: (s - sz.width)/2, y: (s - sz.height)/2 - s*0.05, width: sz.width, height: sz.height))
    }
    if let env = NSImage(systemSymbolName: "envelope.fill", accessibilityDescription: nil)?
        .withSymbolConfiguration(.init(pointSize: rect.width * 0.2, weight: .heavy)
            .applying(.init(paletteColors: [NSColor(calibratedRed: 0.35, green: 0.85, blue: 0.5, alpha: 1)]))) {
        let sz = env.size
        env.draw(in: NSRect(x: rect.maxX - sz.width - rect.width*0.08, y: rect.maxY - sz.height - rect.width*0.08, width: sz.width, height: sz.height))
    }
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}
try? FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)
for (name, px) in [("16x16",16),("16x16@2x",32),("32x32",32),("32x32@2x",64),("128x128",128),
                   ("128x128@2x",256),("256x256",256),("256x256@2x",512),("512x512",512),("512x512@2x",1024)] {
    try! render(px).write(to: URL(fileURLWithPath: "\(out)/icon_\(name).png"))
}
