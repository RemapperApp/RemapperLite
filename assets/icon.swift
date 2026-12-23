// 生成软件图标：一个键帽，上面的 R 最后一笔是箭头。用法：swift assets/icon.swift
import AppKit
let dir = FileManager.default.temporaryDirectory.appendingPathComponent("AppIcon.iconset")
try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
func draw(_ px: Int) -> Data {
    let r = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: r)
    let c = NSGraphicsContext.current!.cgContext
    c.scaleBy(x: CGFloat(px) / 1024, y: CGFloat(px) / 1024)
    func box(_ f: CGRect, _ rad: CGFloat) -> NSBezierPath { NSBezierPath(roundedRect: f, xRadius: rad, yRadius: rad) }
    func color(_ h: Int) -> NSColor { NSColor(srgbRed: CGFloat(h >> 16 & 255) / 255, green: CGFloat(h >> 8 & 255) / 255, blue: CGFloat(h & 255) / 255, alpha: 1) }
    let k = CGFloat(px) / 1024
    NSGradient(starting: color(0x4E8DFF), ending: color(0x4B2FE0))!.draw(in: box(.init(x: 100, y: 100, width: 824, height: 824), 186), angle: -90)
    c.setShadow(offset: .init(width: 0, height: -18 * k), blur: 44 * k, color: NSColor.black.withAlphaComponent(0.32).cgColor)
    color(0xC9D2F2).setFill(); box(.init(x: 212, y: 202, width: 600, height: 600), 138).fill()
    c.setShadow(offset: .zero, blur: 0)
    NSGradient(starting: .white, ending: color(0xF1F4FF))!.draw(in: box(.init(x: 252, y: 278, width: 520, height: 494), 108), angle: -90)
    // 一笔画的 R，最后一笔是箭头
    let p = NSBezierPath()
    p.move(to: .init(x: 404, y: 382)); p.line(to: .init(x: 404, y: 670)); p.line(to: .init(x: 520, y: 670))
    p.appendArc(withCenter: .init(x: 520, y: 596), radius: 74, startAngle: 90, endAngle: -90, clockwise: true); p.line(to: .init(x: 404, y: 522))
    p.move(to: .init(x: 500, y: 522)); p.line(to: .init(x: 644, y: 382))
    p.move(to: .init(x: 556, y: 382)); p.line(to: .init(x: 644, y: 382)); p.line(to: .init(x: 644, y: 470))
    p.lineWidth = 54; p.lineCapStyle = .round; p.lineJoinStyle = .round
    color(0x3B3BE0).setStroke(); p.stroke()
    return r.representation(using: .png, properties: [:])!
}
for (n, px) in [("16x16", 16), ("16x16@2x", 32), ("32x32", 32), ("32x32@2x", 64), ("128x128", 128), ("128x128@2x", 256), ("256x256", 256), ("256x256@2x", 512), ("512x512", 512), ("512x512@2x", 1024)] { try! draw(px).write(to: dir.appendingPathComponent("icon_\(n).png")) }
let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
p.arguments = ["-c", "icns", dir.path, "-o", URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("AppIcon.icns").path]
try! p.run(); p.waitUntilExit()
try? FileManager.default.removeItem(at: dir)
