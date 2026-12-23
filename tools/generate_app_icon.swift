#!/usr/bin/env swift
import AppKit
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let projectDir = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : FileManager.default.currentDirectoryPath)
let srcURL = projectDir.appendingPathComponent("AppIconSource.jpg")

guard let imgSrc = CGImageSourceCreateWithURL(srcURL as CFURL, nil),
      let rawCG = CGImageSourceCreateImageAtIndex(imgSrc, 0, nil) else {
    fputs("Missing AppIconSource.jpg\n", stderr)
    exit(1)
}

// Auto-detect exact bounding box of the bright brushed-titanium squircle rim against the dark grey ~45/255 margin
let sw = rawCG.width
let sh = rawCG.height
var rawPixels = [UInt8](repeating: 0, count: sw * sh * 4)
let space = CGColorSpaceCreateDeviceRGB()
let scanCtx = CGContext(
    data: &rawPixels, width: sw, height: sh, bitsPerComponent: 8, bytesPerRow: sw * 4,
    space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
)!
scanCtx.draw(rawCG, in: CGRect(x: 0, y: 0, width: sw, height: sh))

func lumAt(_ x: Int, _ y: Int) -> Int {
    let i = (y * sw + x) * 4
    return (Int(rawPixels[i]) + Int(rawPixels[i + 1]) + Int(rawPixels[i + 2])) / 3
}

let midX = sw / 2
let midY = sh / 2
var leftEdge = 0
for x in 0..<midX {
    if lumAt(x, midY) > 105 { leftEdge = x; break }
}
var rightEdge = sw - 1
for x in stride(from: sw - 1, through: midX, by: -1) {
    if lumAt(x, midY) > 105 { rightEdge = x; break }
}
var topEdge = 0
for y in 0..<midY {
    if lumAt(midX, y) > 105 { topEdge = y; break }
}
var bottomEdge = sh - 1
for y in stride(from: sh - 1, through: midY, by: -1) {
    if lumAt(midX, y) > 105 { bottomEdge = y; break }
}

print("Detected squircle bounds in \(sw)x\(sh): L=\(leftEdge) R=\(rightEdge) T=\(topEdge) B=\(bottomEdge)")

let cropRect = CGRect(
    x: leftEdge,
    y: topEdge,
    width: max(100, rightEdge - leftEdge + 1),
    height: max(100, bottomEdge - topEdge + 1)
)
let croppedSquircle = rawCG.cropping(to: cropRect) ?? rawCG

func renderMacIcon(px: Int) -> CGImage {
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

    // Clear 100% transparent background
    cg.clear(CGRect(x: 0, y: 0, width: s, height: s))

    // Standard Apple macOS Sequoia HIG squircle proportion (824 / 1024 = 80.5% body + 22.5% corner radius)
    let bodySize = s * 0.824
    let offset = (s - bodySize) / 2.0
    let bodyRect = NSRect(x: offset, y: offset + s * 0.006, width: bodySize, height: bodySize)
    let cornerRad = bodySize * 0.228

    // Native macOS ambient drop shadow outside squircle
    cg.saveGState()
    cg.setShadow(offset: CGSize(width: 0, height: -s * 0.018), blur: s * 0.038, color: NSColor(calibratedWhite: 0, alpha: 0.42).cgColor)
    let shadowPath = NSBezierPath(roundedRect: bodyRect, xRadius: cornerRad, yRadius: cornerRad)
    NSColor.black.setFill()
    shadowPath.fill()
    cg.restoreGState()

    // Clip strictly to smooth rounded squircle so outer dark margin becomes 100% transparent!
    cg.saveGState()
    let clipPath = NSBezierPath(roundedRect: bodyRect, xRadius: cornerRad, yRadius: cornerRad)
    clipPath.addClip()
    cg.interpolationQuality = .high
    cg.draw(croppedSquircle, in: bodyRect)
    cg.restoreGState()

    NSGraphicsContext.restoreGraphicsState()
    return rep.cgImage!
}

// Save a 512px PNG preview to verify transparent squircle crop visually
let previewURL = URL(fileURLWithPath: "/tmp/diskslim_icon_preview.png")
if let pDest = CGImageDestinationCreateWithURL(previewURL as CFURL, UTType.png.identifier as CFString, 1, nil) {
    CGImageDestinationAddImage(pDest, renderMacIcon(px: 512), nil)
    CGImageDestinationFinalize(pDest)
}

let outICNS = projectDir.appendingPathComponent("AppIcon.icns")
guard let icnsDest = CGImageDestinationCreateWithURL(outICNS as CFURL, "com.apple.icns" as CFString, 4, nil) else {
    fputs("CGImageDestination icns failed\n", stderr)
    exit(1)
}
for px in [1024, 512, 256, 128] {
    CGImageDestinationAddImage(icnsDest, renderMacIcon(px: px), nil)
}
if !CGImageDestinationFinalize(icnsDest) {
    fputs("Finalize icns failed\n", stderr)
    exit(1)
}
print("Generated high-craft 3D \(outICNS.path)")
