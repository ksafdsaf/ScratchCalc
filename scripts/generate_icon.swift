#!/usr/bin/env swift
import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

let outputPath = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "AppIcon.icns"

// Standard Apple ICNS OSType chunks supporting PNG payloads
let specs: [(String, Int)] = [
    ("icp4", 16),
    ("ic11", 32),
    ("icp5", 32),
    ("ic12", 64),
    ("icp6", 64),
    ("ic07", 128),
    ("ic13", 256),
    ("ic08", 256),
    ("ic14", 512),
    ("ic09", 512),
    ("ic10", 1024)
]

func addRoundedRect(_ ctx: CGContext, rect: CGRect, radius: CGFloat) {
    let path = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
    ctx.addPath(path)
}

func renderPNG(size: Int) throws -> Data {
    let s = CGFloat(size)
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    guard let ctx = CGContext(
        data: nil,
        width: size,
        height: size,
        bitsPerComponent: 8,
        bytesPerRow: size * 4,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else {
        throw NSError(domain: "ScratchCalcIcon", code: 1, userInfo: nil)
    }

    ctx.clear(CGRect(x: 0, y: 0, width: s, height: s))

    let inset = s * 0.08
    let cardRect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let radius = s * 0.20

    // Minimal dark monochrome squircle background
    ctx.saveGState()
    addRoundedRect(ctx, rect: cardRect, radius: radius)
    ctx.setFillColor(red: 0.10, green: 0.10, blue: 0.11, alpha: 1.0)
    ctx.fillPath()

    // Clip inside card for ruled lines
    addRoundedRect(ctx, rect: cardRect, radius: radius)
    ctx.clip()

    // Subtle horizontal ruled lines
    ctx.setStrokeColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.16)
    ctx.setLineWidth(max(1.0, s * 0.014))
    for frac in [0.34, 0.50, 0.66] {
        let y = s * frac
        ctx.move(to: CGPoint(x: s * 0.20, y: y))
        ctx.addLine(to: CGPoint(x: s * 0.80, y: y))
    }
    ctx.strokePath()
    ctx.restoreGState()

    // Subtle outer border
    addRoundedRect(ctx, rect: cardRect, radius: radius)
    ctx.setStrokeColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.16)
    ctx.setLineWidth(max(1.0, s * 0.012))
    ctx.strokePath()

    // Crisp white '=' symbol in center
    ctx.setFillColor(red: 0.96, green: 0.96, blue: 0.96, alpha: 1.0)
    let barW = s * 0.34
    let barH = max(1.5, s * 0.065)
    let barX = (s - barW) / 2.0
    let gap = s * 0.085
    let topBar = CGRect(x: barX, y: s * 0.5 + gap * 0.5, width: barW, height: barH)
    let botBar = CGRect(x: barX, y: s * 0.5 - gap * 0.5 - barH, width: barW, height: barH)
    addRoundedRect(ctx, rect: topBar, radius: barH / 2.0)
    ctx.fillPath()
    addRoundedRect(ctx, rect: botBar, radius: barH / 2.0)
    ctx.fillPath()

    let mutableData = CFDataCreateMutable(nil, 0)!
    guard let image = ctx.makeImage(),
          let dest = CGImageDestinationCreateWithData(mutableData, UTType.png.identifier as CFString, 1, nil) else {
        throw NSError(domain: "ScratchCalcIcon", code: 2, userInfo: nil)
    }
    CGImageDestinationAddImage(dest, image, nil)
    guard CGImageDestinationFinalize(dest) else {
        throw NSError(domain: "ScratchCalcIcon", code: 3, userInfo: nil)
    }
    return mutableData as Data
}

func appendUInt32BigEndian(_ data: inout Data, _ value: UInt32) {
    var be = value.bigEndian
    withUnsafeBytes(of: &be) { data.append(contentsOf: $0) }
}

var body = Data()
for (chunkType, px) in specs {
    let png = try renderPNG(size: px)
    body.append(contentsOf: chunkType.utf8)
    appendUInt32BigEndian(&body, UInt32(8 + png.count))
    body.append(png)
}

var icns = Data("icns".utf8)
appendUInt32BigEndian(&icns, UInt32(8 + body.count))
icns.append(body)

let outURL = URL(fileURLWithPath: outputPath)
try FileManager.default.createDirectory(at: outURL.deletingLastPathComponent(), withIntermediateDirectories: true)
try icns.write(to: outURL)
print("Generated \(outputPath) (\(icns.count) bytes)")
