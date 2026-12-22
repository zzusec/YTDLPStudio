#!/usr/bin/env swift
import AppKit
import CoreGraphics
import Foundation

let args = CommandLine.arguments
guard args.count >= 2 else {
    fputs("Usage: generate-icon.swift <output-icns-path>\n", stderr)
    exit(1)
}

let outputICNSPath = args[1]
let fm = FileManager.default
let tempDir = URL(fileURLWithPath: NSTemporaryDirectory())
    .appendingPathComponent("ytdlpstudio-icon-\(UUID().uuidString)")
let iconsetDir = tempDir.appendingPathComponent("AppIcon.iconset")
try fm.createDirectory(at: iconsetDir, withIntermediateDirectories: true)
defer { try? fm.removeItem(at: tempDir) }

func renderIcon(pixelSize: Int) throws -> Data {
    let size = CGFloat(pixelSize)
    guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
          let ctx = CGContext(
              data: nil,
              width: pixelSize,
              height: pixelSize,
              bitsPerComponent: 8,
              bytesPerRow: 0,
              space: colorSpace,
              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
          ) else {
        throw NSError(domain: "IconGen", code: 1)
    }

    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)

    // macOS standard squircle inset (~10% margin)
    let inset = size * 0.095
    let bodyRect = CGRect(x: inset, y: inset, width: size - inset * 2, height: size - inset * 2)
    let cornerRadius = bodyRect.width * 0.225
    let squirclePath = CGPath(roundedRect: bodyRect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)

    // Subtle drop shadow
    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -size * 0.02),
        blur: size * 0.045,
        color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.28)
    )
    ctx.addPath(squirclePath)
    ctx.setFillColor(CGColor(red: 0.08, green: 0.11, blue: 0.19, alpha: 1.0))
    ctx.fillPath()
    ctx.restoreGState()

    // Deep slate-indigo gradient body
    ctx.saveGState()
    ctx.addPath(squirclePath)
    ctx.clip()

    let gradColors = [
        CGColor(red: 0.14, green: 0.24, blue: 0.52, alpha: 1.0),
        CGColor(red: 0.07, green: 0.10, blue: 0.20, alpha: 1.0)
    ] as CFArray
    let locations: [CGFloat] = [0.0, 1.0]
    if let grad = CGGradient(colorsSpace: colorSpace, colors: gradColors, locations: locations) {
        ctx.drawLinearGradient(
            grad,
            start: CGPoint(x: size * 0.25, y: size - inset),
            end: CGPoint(x: size * 0.75, y: inset),
            options: []
        )
    }

    // Inner highlight border
    ctx.addPath(squirclePath)
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.18))
    ctx.setLineWidth(max(1.0, size * 0.012))
    ctx.strokePath()
    ctx.restoreGState()

    // Center emblem: clean downward arrow + receiver tray
    let cx = size * 0.5
    let cy = size * 0.52

    // Coral-cyan accent circle halo behind arrow
    let discR = size * 0.245
    let discRect = CGRect(x: cx - discR, y: cy - discR, width: discR * 2, height: discR * 2)
    ctx.saveGState()
    ctx.addEllipse(in: discRect)
    ctx.setFillColor(CGColor(red: 0.22, green: 0.56, blue: 0.98, alpha: 0.22))
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)
    ctx.setStrokeColor(CGColor(red: 0.97, green: 0.99, blue: 1.0, alpha: 1.0))
    let strokeW = size * 0.068
    ctx.setLineWidth(strokeW)

    // Vertical shaft
    let topY = size * 0.69
    let tipY = size * 0.39
    ctx.move(to: CGPoint(x: cx, y: topY))
    ctx.addLine(to: CGPoint(x: cx, y: tipY))
    ctx.strokePath()

    // Arrowhead wings
    let wingDX = size * 0.135
    let wingDY = size * 0.135
    ctx.move(to: CGPoint(x: cx - wingDX, y: tipY + wingDY))
    ctx.addLine(to: CGPoint(x: cx, y: tipY))
    ctx.addLine(to: CGPoint(x: cx + wingDX, y: tipY + wingDY))
    ctx.strokePath()

    // Tray bar underneath with vibrant cyan accent
    let trayY = size * 0.285
    let trayHalfW = size * 0.165
    ctx.setStrokeColor(CGColor(red: 0.28, green: 0.84, blue: 0.96, alpha: 1.0))
    ctx.setLineWidth(size * 0.056)
    ctx.move(to: CGPoint(x: cx - trayHalfW, y: trayY))
    ctx.addLine(to: CGPoint(x: cx + trayHalfW, y: trayY))
    ctx.strokePath()
    ctx.restoreGState()

    guard let cgImage = ctx.makeImage() else {
        throw NSError(domain: "IconGen", code: 2)
    }
    let rep = NSBitmapImageRep(cgImage: cgImage)
    guard let pngData = rep.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "IconGen", code: 3)
    }
    return pngData
}

let specs: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

for (name, px) in specs {
    let data = try renderIcon(pixelSize: px)
    try data.write(to: iconsetDir.appendingPathComponent(name))
}

let outURL = URL(fileURLWithPath: outputICNSPath)
try fm.createDirectory(at: outURL.deletingLastPathComponent(), withIntermediateDirectories: true)

let proc = Process()
proc.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
proc.arguments = ["-c", "icns", iconsetDir.path, "-o", outURL.path]
try proc.run()
proc.waitUntilExit()
guard proc.terminationStatus == 0 else {
    fputs("iconutil failed with status \(proc.terminationStatus)\n", stderr)
    exit(proc.terminationStatus)
}
