#!/usr/bin/env swift
import AppKit
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let projectDir = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : FileManager.default.currentDirectoryPath)
let iconsetDir = URL(fileURLWithPath: "/tmp/DiskSlimAppIcon.iconset")
try? FileManager.default.removeItem(at: iconsetDir)
try FileManager.default.createDirectory(at: iconsetDir, withIntermediateDirectories: true)

func col(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1.0) -> NSColor {
    NSColor(srgbRed: r / 255.0, green: g / 255.0, blue: b / 255.0, alpha: a)
}

func renderIcon(px: Int) -> CGImage {
    let s = CGFloat(px)
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    )!
    NSGraphicsContext.saveGraphicsState()
    let ctx = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.current = ctx
    let cg = ctx.cgContext
    let space = CGColorSpaceCreateDeviceRGB()

    let pad = s * 0.08
    let rect = NSRect(x: pad, y: pad, width: s - pad * 2, height: s - pad * 2)
    let squircle = NSBezierPath(roundedRect: rect, xRadius: s * 0.21, yRadius: s * 0.21)
    cg.saveGState()
    squircle.addClip()

    if let bg = CGGradient(colorsSpace: space, colors: [col(13, 24, 44).cgColor, col(7, 12, 24).cgColor] as CFArray, locations: [0.0, 1.0]) {
        cg.drawLinearGradient(bg, start: CGPoint(x: s * 0.2, y: s * 0.9), end: CGPoint(x: s * 0.8, y: s * 0.1), options: [])
    }
    if let glow = CGGradient(colorsSpace: space, colors: [col(45, 212, 191, 0.42).cgColor, col(59, 130, 246, 0.0).cgColor] as CFArray, locations: [0.0, 1.0]) {
        cg.drawRadialGradient(glow, startCenter: CGPoint(x: s * 0.5, y: s * 0.55), startRadius: 0, endCenter: CGPoint(x: s * 0.5, y: s * 0.55), endRadius: s * 0.46, options: [.drawsBeforeStartLocation])
    }
    cg.restoreGState()

    col(45, 212, 191, 0.55).setStroke()
    squircle.lineWidth = max(1.0, s * 0.018)
    squircle.stroke()

    // Sleek SSD body
    let driveRect = NSRect(x: s * 0.24, y: s * 0.26, width: s * 0.52, height: s * 0.48)
    let drivePath = NSBezierPath(roundedRect: driveRect, xRadius: s * 0.09, yRadius: s * 0.09)
    col(22, 34, 56, 0.95).setFill()
    drivePath.fill()
    col(96, 165, 250, 0.85).setStroke()
    drivePath.lineWidth = max(1.0, s * 0.022)
    drivePath.stroke()

    // Glowing storage gauge ring inside SSD
    let ringCenter = NSPoint(x: s * 0.50, y: s * 0.52)
    let ringRad = s * 0.135
    let track = NSBezierPath()
    track.appendArc(withCenter: ringCenter, radius: ringRad, startAngle: 0, endAngle: 360)
    col(255, 255, 255, 0.12).setStroke()
    track.lineWidth = max(1.5, s * 0.042)
    track.stroke()

    let arc = NSBezierPath()
    arc.appendArc(withCenter: ringCenter, radius: ringRad, startAngle: 90, endAngle: -165, clockwise: true)
    col(52, 211, 153).setStroke()
    arc.lineWidth = max(1.5, s * 0.045)
    arc.lineCapStyle = .round
    arc.stroke()

    // Bottom SSD activity LED bar
    let led = NSBezierPath(roundedRect: NSRect(x: s * 0.36, y: s * 0.31, width: s * 0.28, height: s * 0.035), xRadius: s * 0.018, yRadius: s * 0.018)
    col(52, 211, 153).setFill()
    led.fill()

    NSGraphicsContext.restoreGraphicsState()
    return rep.cgImage!
}

let outICNS = projectDir.appendingPathComponent("AppIcon.icns")
guard let icnsDest = CGImageDestinationCreateWithURL(outICNS as CFURL, "com.apple.icns" as CFString, 4, nil) else {
    fputs("CGImageDestination icns failed\n", stderr)
    exit(1)
}
for px in [1024, 512, 256, 128] {
    CGImageDestinationAddImage(icnsDest, renderIcon(px: px), nil)
}
if !CGImageDestinationFinalize(icnsDest) {
    fputs("Finalize icns failed\n", stderr)
    exit(1)
}
print("Generated \(outICNS.path)")
