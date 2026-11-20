import AppKit
import CoreGraphics
import Foundation

func loadWhiteMaskedLogo(from path: String) -> CGImage? {
    guard let img = NSImage(contentsOfFile: path),
          let tiff = img.tiffRepresentation,
          let rep = NSBitmapImageRep(data: tiff),
          let cgSrc = rep.cgImage else {
        return nil
    }
    let w = cgSrc.width
    let h = cgSrc.height
    var rgba = [UInt8](repeating: 0, count: w * h * 4)
    guard let ctx = CGContext(
        data: &rgba,
        width: w,
        height: h,
        bitsPerComponent: 8,
        bytesPerRow: w * 4,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { return nil }
    ctx.draw(cgSrc, in: CGRect(x: 0, y: 0, width: w, height: h))

    // Convert dark monogram on light opaque background into pure crisp white with anti-aliased alpha
    for i in stride(from: 0, to: rgba.count, by: 4) {
        let r = Double(rgba[i]) / 255.0
        let g = Double(rgba[i + 1]) / 255.0
        let b = Double(rgba[i + 2]) / 255.0
        let a = Double(rgba[i + 3]) / 255.0
        let lum = (0.299 * r + 0.587 * g + 0.114 * b)
        // Map near-white background (>0.82) to 0 alpha, dark strokes (<0.25) to 1 alpha
        let rawAlpha = min(1.0, max(0.0, (0.82 - lum) / 0.57)) * a
        let outA = UInt8((rawAlpha * 255.0).rounded())
        // Premultiplied white = (outA, outA, outA, outA)
        rgba[i] = outA
        rgba[i + 1] = outA
        rgba[i + 2] = outA
        rgba[i + 3] = outA
    }

    return ctx.makeImage()
}

func renderAppIcon(size: Int, maskedLogo: CGImage?) -> NSBitmapImageRep? {
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: size,
        pixelsHigh: size,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: size * 4,
        bitsPerPixel: 32
    ) else { return nil }

    guard let nsCtx = NSGraphicsContext(bitmapImageRep: rep) else { return nil }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = nsCtx
    let cg = nsCtx.cgContext
    let s = CGFloat(size)

    cg.clear(CGRect(x: 0, y: 0, width: s, height: s))

    // Native macOS squircle inset (matching 824x824 inside 1024x1024 canvas)
    let inset = s * (100.0 / 1024.0)
    let cardRect = CGRect(x: inset, y: inset, width: s - inset * 2.0, height: s - inset * 2.0)
    let cornerRadius = cardRect.width * 0.2237
    let squirclePath = NSBezierPath(roundedRect: cardRect, xRadius: cornerRadius, yRadius: cornerRadius)

    // Subtle outer drop shadow for depth
    cg.saveGState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor(calibratedWhite: 0, alpha: 0.42)
    shadow.shadowBlurRadius = s * 0.025
    shadow.shadowOffset = NSSize(width: 0, height: -s * 0.012)
    shadow.set()
    NSColor(calibratedRed: 0.067, green: 0.075, blue: 0.102, alpha: 1.0).setFill()
    squirclePath.fill()
    cg.restoreGState()

    // Clip to squircle for internal gradients & strokes
    cg.saveGState()
    squirclePath.addClip()

    // Deep obsidian-slate gradient (#11131A -> #1B1F2E)
    let colors = [
        CGColor(red: 0x11 / 255.0, green: 0x13 / 255.0, blue: 0x1A / 255.0, alpha: 1.0),
        CGColor(red: 0x16 / 255.0, green: 0x19 / 255.0, blue: 0x24 / 255.0, alpha: 1.0),
        CGColor(red: 0x1B / 255.0, green: 0x1F / 255.0, blue: 0x2E / 255.0, alpha: 1.0)
    ] as CFArray
    if let bgGrad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0.0, 0.5, 1.0]) {
        cg.drawLinearGradient(
            bgGrad,
            start: CGPoint(x: cardRect.midX, y: cardRect.maxY),
            end: CGPoint(x: cardRect.midX, y: cardRect.minY),
            options: []
        )
    }

    // Subtle studio blue & violet ambient glows behind monogram
    let blueGlowColors = [
        CGColor(red: 0x1A / 255.0, green: 0x73 / 255.0, blue: 0xE8 / 255.0, alpha: 0.24),
        CGColor(red: 0x1A / 255.0, green: 0x73 / 255.0, blue: 0xE8 / 255.0, alpha: 0.0)
    ] as CFArray
    if let blueGlow = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: blueGlowColors, locations: [0.0, 1.0]) {
        let center = CGPoint(x: cardRect.minX + cardRect.width * 0.28, y: cardRect.maxY - cardRect.height * 0.26)
        cg.drawRadialGradient(blueGlow, startCenter: center, startRadius: 0, endCenter: center, endRadius: cardRect.width * 0.55, options: [])
    }

    let violetGlowColors = [
        CGColor(red: 0xAF / 255.0, green: 0x52 / 255.0, blue: 0xDE / 255.0, alpha: 0.20),
        CGColor(red: 0xAF / 255.0, green: 0x52 / 255.0, blue: 0xDE / 255.0, alpha: 0.0)
    ] as CFArray
    if let violetGlow = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: violetGlowColors, locations: [0.0, 1.0]) {
        let center = CGPoint(x: cardRect.maxX - cardRect.width * 0.22, y: cardRect.minY + cardRect.height * 0.28)
        cg.drawRadialGradient(violetGlow, startCenter: center, startRadius: 0, endCenter: center, endRadius: cardRect.width * 0.52, options: [])
    }

    // Top specular glass sheen
    let sheenColors = [
        CGColor(red: 1, green: 1, blue: 1, alpha: 0.14),
        CGColor(red: 1, green: 1, blue: 1, alpha: 0.0)
    ] as CFArray
    if let sheenGrad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: sheenColors, locations: [0.0, 1.0]) {
        cg.drawLinearGradient(
            sheenGrad,
            start: CGPoint(x: cardRect.midX, y: cardRect.maxY),
            end: CGPoint(x: cardRect.midX, y: cardRect.maxY - cardRect.height * 0.38),
            options: []
        )
    }

    // Centered white monogram with soft glow + crisp blue/violet studio accent dot tint
    if let logo = maskedLogo {
        let logoSize = cardRect.width * 0.62
        let logoRect = CGRect(
            x: cardRect.midX - logoSize * 0.5,
            y: cardRect.midY - logoSize * 0.5,
            width: logoSize,
            height: logoSize
        )

        // Draw tinted soft drop glow beneath white monogram
        cg.saveGState()
        cg.setShadow(
            offset: CGSize(width: 0, height: -s * 0.008),
            blur: s * 0.032,
            color: CGColor(red: 0.38, green: 0.65, blue: 1.0, alpha: 0.45)
        )
        cg.draw(logo, in: logoRect)
        cg.restoreGState()
    }

    // Subtle inner rim highlight stroke
    let rimRect = cardRect.insetBy(dx: max(1.0, s * 0.002), dy: max(1.0, s * 0.002))
    let rimPath = NSBezierPath(roundedRect: rimRect, xRadius: cornerRadius - 1, yRadius: cornerRadius - 1)
    NSColor(calibratedWhite: 1.0, alpha: 0.14).setStroke()
    rimPath.lineWidth = max(1.0, s * 0.004)
    rimPath.stroke()

    cg.restoreGState()
    NSGraphicsContext.restoreGraphicsState()
    return rep
}

let cwd = FileManager.default.currentDirectoryPath
let logoPath = "\(cwd)/Resources/Images/logo.png"
let iconsetPath = "\(cwd)/AppIcon.iconset"
let icnsPath = "\(cwd)/AppIcon.icns"

try? FileManager.default.removeItem(atPath: iconsetPath)
try FileManager.default.createDirectory(atPath: iconsetPath, withIntermediateDirectories: true)

let maskedLogo = loadWhiteMaskedLogo(from: logoPath)
if maskedLogo == nil {
    fputs("Warning: failed to load Resources/Images/logo.png\n", stderr)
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

for (filename, px) in specs {
    if let rep = renderAppIcon(size: px, maskedLogo: maskedLogo),
       let png = rep.representation(using: .png, properties: [:]) {
        try png.write(to: URL(fileURLWithPath: "\(iconsetPath)/\(filename)"))
    }
}

let proc = Process()
proc.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
proc.arguments = ["-c", "icns", iconsetPath, "-o", icnsPath]
try proc.run()
proc.waitUntilExit()

try? FileManager.default.removeItem(atPath: iconsetPath)

if proc.terminationStatus == 0 {
    print("Generated AppIcon.icns successfully.")
} else {
    fputs("iconutil failed with status \(proc.terminationStatus)\n", stderr)
    exit(1)
}
