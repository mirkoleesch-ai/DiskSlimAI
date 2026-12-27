#!/usr/bin/env swift
import AppKit
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let W: CGFloat = 1270
let H: CGFloat = 760

func col(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1.0) -> NSColor {
    NSColor(srgbRed: r / 255.0, green: g / 255.0, blue: b / 255.0, alpha: a)
}

let bgTop = col(8, 22, 36)
let bgBot = col(5, 11, 20)
let winBg = col(14, 23, 35, 0.98)
let cardBg = col(20, 33, 49, 0.96)
let cardHi = col(24, 42, 62, 0.96)
let borderTeal = col(20, 184, 166, 0.42)
let borderSoft = col(148, 163, 184, 0.18)
let teal = col(20, 184, 166)
let mint = col(94, 234, 212)
let sky = col(56, 189, 248)
let indigo = col(129, 140, 248)
let amber = col(245, 158, 11)
let green = col(34, 197, 94)
let txtPrimary = col(241, 245, 249)
let txtMuted = col(148, 163, 184)

func box(_ rect: NSRect, r: CGFloat, fill: NSColor, stroke: NSColor? = nil, lw: CGFloat = 1.0) {
    let p = NSBezierPath(roundedRect: rect, xRadius: r, yRadius: r)
    fill.setFill()
    p.fill()
    if let s = stroke {
        s.setStroke()
        p.lineWidth = lw
        p.stroke()
    }
}

func drawText(_ s: String, x: CGFloat, y: CGFloat, size: CGFloat, weight: NSFont.Weight = .regular, color: NSColor = txtPrimary, mono: Bool = false) {
    let font = mono ? NSFont.monospacedSystemFont(ofSize: size, weight: weight) : NSFont.systemFont(ofSize: size, weight: weight)
    let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
    (s as NSString).draw(at: NSPoint(x: x, y: y), withAttributes: attrs)
}

func saveCanvas(_ outPath: String, draw: () -> Void) throws {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: Int(W),
        pixelsHigh: Int(H),
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let grad = NSGradient(starting: bgBot, ending: bgTop)!
    grad.draw(in: NSRect(x: 0, y: 0, width: W, height: H), angle: 90)
    draw()
    NSGraphicsContext.restoreGraphicsState()
    let png = rep.representation(using: .png, properties: [:])!
    try png.write(to: URL(fileURLWithPath: outPath))
}

let outDir = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("landing")

// SLIDE 1: Local AI Manifest Diet, Xcode & Safe Browser Cleaner
try saveCanvas(outDir.appendingPathComponent("diskslim-ph-slide1-ai-cleaner.png").path) {
    // Top macOS Menu Bar
    box(NSRect(x: 0, y: H - 34, width: W, height: 34), r: 0, fill: col(7, 13, 22, 0.92))
    drawText("   Finder   File   Edit   View", x: 22, y: H - 24, size: 13, weight: .semibold)
    box(NSRect(x: W - 260, y: H - 29, width: 238, height: 24), r: 12, fill: col(20, 184, 166, 0.2), stroke: borderTeal)
    drawText("💾 DiskSlim AI • 46.8 GB Reclaimable", x: W - 246, y: H - 23, size: 12, weight: .bold, color: mint)

    // Headline left/top
    drawText("DISKSLIM AI v1.2.1  •  1.1 MB NATIVE SWIFT FOR APPLE SILICON", x: 64, y: H - 84, size: 14, weight: .heavy, color: mint)
    drawText("Reclaim 15–80 GB of Hidden AI, Xcode & Browser Bloat.", x: 64, y: H - 126, size: 33, weight: .heavy)
    drawText("100% Trash-Safe (Never rm -rf)  •  Active Ollama Manifests & Browser Logins Protected  •  Zero Subscription", x: 64, y: H - 154, size: 15.5, weight: .medium, color: txtMuted)

    // App Window Frame
    let wx: CGFloat = 64, wy: CGFloat = 46, ww: CGFloat = W - 128, wh: CGFloat = 532
    box(NSRect(x: wx, y: wy, width: ww, height: wh), r: 20, fill: winBg, stroke: borderTeal, lw: 1.4)

    // Window Header
    box(NSRect(x: wx + 22, y: wy + wh - 84, width: ww - 44, height: 64), r: 14, fill: cardHi, stroke: borderSoft)
    drawText("46.8 GB Ready to Move Safely to macOS Trash", x: wx + 42, y: wy + wh - 48, size: 21, weight: .bold, color: mint)
    drawText("Deep Scan completed in 0.8s  •  4 active Ollama models & 6 browser login stores locked & protected ✓", x: wx + 42, y: wy + wh - 70, size: 13, weight: .medium, color: txtMuted)
    box(NSRect(x: wx + ww - 220, y: wy + wh - 68, width: 178, height: 32), r: 16, fill: col(34, 197, 94, 0.18), stroke: green)
    drawText("✓ PRO • OFFLINE ED25519", x: wx + ww - 203, y: wy + wh - 58, size: 12, weight: .bold, color: green)

    let rows: [(String, String, String, NSColor)] = [
        ("🧠  Local AI & Ollama Model Bloat", "3 orphaned ~/.ollama/models/blobs (sha256-*) + stale HuggingFace snapshots  •  Active manifests untouched", "24.6 GB", mint),
        ("🛠️  Xcode & Developer Build Caches", "Xcode DerivedData, CoreSimulator caches, SwiftPM build artifacts & inactive >60d node_modules", "13.9 GB", sky),
        ("🍪  Browser Caches (Logins Protected)", "Chrome, Safari/WebKit, Arc & Brave ServiceWorker caches  •  Login cookie SQLite stores kept safe", "5.4 GB", amber),
        ("🧬  2-Stage SHA-256 Exact Duplicates", "Streaming SHA-256 verified byte-identical copies  •  Oldest original file permanently locked", "2.9 GB", indigo)
    ]

    for (idx, item) in rows.enumerated() {
        let ry = wy + wh - 178 - CGFloat(idx) * 82
        box(NSRect(x: wx + 22, y: ry, width: ww - 44, height: 70), r: 13, fill: cardBg, stroke: borderSoft)
        drawText(item.0, x: wx + 42, y: ry + 41, size: 16.5, weight: .bold)
        drawText(item.1, x: wx + 42, y: ry + 17, size: 12.8, weight: .regular, color: txtMuted)
        box(NSRect(x: wx + ww - 165, y: ry + 18, width: 120, height: 34), r: 10, fill: item.3.withAlphaComponent(0.16), stroke: item.3)
        drawText(item.2, x: wx + ww - 137, y: ry + 27, size: 16, weight: .heavy, color: item.3, mono: true)
    }

    // Bottom Action Bar
    box(NSRect(x: wx + 22, y: wy + 18, width: ww - 44, height: 54), r: 13, fill: teal)
    drawText("🗑️  Move 46.8 GB Safely to macOS Trash (1-Click Reversible)      •      brew install --cask mirkoleesch-ai/macguardian/diskslim-ai", x: wx + 54, y: wy + 37, size: 15, weight: .bold, color: .white)
}

// SLIDE 2: Magic-Byte File Recovery + MacGuardian AI External USB Co-Pilot + 8 Languages
try saveCanvas(outDir.appendingPathComponent("diskslim-ph-slide2-recovery-coop.png").path) {
    drawText("PRO+ DATA RECOVERY  &  MACGUARDIAN AI EXTERNAL DRIVE CO-PILOT", x: 64, y: H - 64, size: 14, weight: .heavy, color: sky)
    drawText("Rescue Deleted Files & Pre-Screen USB Drives for AI Trojans.", x: 64, y: H - 106, size: 32, weight: .heavy)
    drawText("Native in 8 Languages (EN • DE • 日本語 • ES • FR • 简体中文 • PT • 한국어)  •  One-Time €19 Lifetime License (Zero Telemetry)", x: 64, y: H - 134, size: 15, weight: .medium, color: txtMuted)

    let cw: CGFloat = (W - 152) / 2
    let cy: CGFloat = 56, ch: CGFloat = 536

    // Left Card: Magic-Byte File Recovery
    box(NSRect(x: 64, y: cy, width: cw, height: ch), r: 18, fill: winBg, stroke: indigo, lw: 1.4)
    drawText("🛟  Magic-Byte File Rescue & Carving", x: 90, y: cy + ch - 48, size: 20, weight: .bold, color: indigo)
    drawText("Scans Trash, external .Trashes & AutoSave buffers + carves raw streams:", x: 90, y: cy + ch - 74, size: 13, color: txtMuted)

    let rescued: [(String, String, String)] = [
        ("Q4_Architecture_Deck.pdf", "%PDF-1.7 … %%EOF stream carved • 14.2 MB", "100% Intact"),
        ("Product_Shoot_RAW_042.jpg", "FF D8 FF … FF D9 JPEG stream • 8.7 MB", "100% Intact"),
        ("UI_Mockup_Final_v3.png", "89 50 4E 47 … IEND PNG stream • 4.1 MB", "99% Intact"),
        ("External_SSD/.Trashes/Report.pdf", "Deleted from USB-C drive • 6.8 MB", "Recoverable")
    ]
    for (i, r) in rescued.enumerated() {
        let ry = cy + ch - 166 - CGFloat(i) * 82
        box(NSRect(x: 88, y: ry, width: cw - 48, height: 68), r: 12, fill: cardBg, stroke: borderSoft)
        drawText(r.0, x: 106, y: ry + 40, size: 14.5, weight: .bold, mono: true)
        drawText(r.1, x: 106, y: ry + 16, size: 12, color: txtMuted)
        drawText(r.2, x: 88 + cw - 155, y: ry + 28, size: 12.5, weight: .bold, color: green)
    }
    box(NSRect(x: 88, y: cy + 24, width: cw - 48, height: 48), r: 11, fill: indigo)
    drawText("✓  Restore Selected Files to ~/Downloads/DiskSlim-Recovered", x: 114, y: cy + 41, size: 13.8, weight: .bold, color: .white)

    // Right Card: MacGuardian AI Co-Pilot + Smart Search
    let rx: CGFloat = 64 + cw + 24
    box(NSRect(x: rx, y: cy, width: cw, height: ch), r: 18, fill: winBg, stroke: borderTeal, lw: 1.4)
    drawText("🛡️  MacGuardian AI External Drive Shield", x: rx + 26, y: cy + ch - 48, size: 20, weight: .bold, color: mint)
    drawText("Pre-screens mounted USB/SSD drives BEFORE cleaning hidden junk:", x: rx + 26, y: cy + ch - 74, size: 13, color: txtMuted)

    let checks: [(String, String, NSColor)] = [
        ("Quarantined: Invoice_2026.pdf.command", "Double-extension macOS dropper blocked before USB cleanup", amber),
        ("Clean: Hidden U+E0001 Prompt-Injection Scan", "0 invisible Unicode tag payloads found on external volume", green),
        ("Ready: 3.4 GB ._* AppleDouble & .Spotlight-V100", "Safe to move to Trash after threat clearance ✓", mint)
    ]
    for (i, c) in checks.enumerated() {
        let ry = cy + ch - 168 - CGFloat(i) * 86
        box(NSRect(x: rx + 24, y: ry, width: cw - 48, height: 70), r: 12, fill: cardBg, stroke: borderSoft)
        drawText(c.0, x: rx + 42, y: ry + 41, size: 14, weight: .bold, color: c.2)
        drawText(c.1, x: rx + 42, y: ry + 17, size: 12.2, color: txtMuted)
    }

    // Natural Language Smart Search Box
    box(NSRect(x: rx + 24, y: cy + 24, width: cw - 48, height: 112), r: 12, fill: cardHi, stroke: sky)
    drawText("🔍  Instant Natural-Language Smart Search", x: rx + 42, y: cy + 104, size: 14.5, weight: .bold, color: sky)
    drawText(">  \"videos > 500mb\"   •   \"dmg older than 30 days\"   •   \"ollama\"", x: rx + 42, y: cy + 74, size: 12.8, weight: .semibold, color: txtPrimary, mono: true)
    drawText("Finds oversized files across internal SSD & external drives in milliseconds.", x: rx + 42, y: cy + 44, size: 12.2, color: txtMuted)
}

print("RENDERED_DISKSLIM_PH_GALLERY_OK")
