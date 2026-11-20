import SwiftUI
import AppKit
import CoreText

@MainActor
public enum BrandFonts {
    public enum HeadingWeight {
        case regular, medium, semiBold, bold, extraBold

        fileprivate var stem: String {
            switch self {
            case .regular: return "Outfit-Regular"
            case .medium: return "Outfit-Medium"
            case .semiBold: return "Outfit-SemiBold"
            case .bold: return "Outfit-Bold"
            case .extraBold: return "Outfit-ExtraBold"
            }
        }

        fileprivate var systemWeight: Font.Weight {
            switch self {
            case .regular: return .regular
            case .medium: return .medium
            case .semiBold: return .semibold
            case .bold: return .bold
            case .extraBold: return .heavy
            }
        }
    }

    public enum BodyWeight {
        case regular, medium, semiBold, bold

        fileprivate var stem: String {
            switch self {
            case .regular: return "SourceSans3-Regular"
            case .medium: return "SourceSans3-Medium"
            case .semiBold: return "SourceSans3-SemiBold"
            case .bold: return "SourceSans3-Bold"
            }
        }

        fileprivate var systemWeight: Font.Weight {
            switch self {
            case .regular: return .regular
            case .medium: return .medium
            case .semiBold: return .semibold
            case .bold: return .bold
            }
        }
    }

    private static var postScriptNamesByStem: [String: String] = [:]
    private static var didRegister = false

    public static func registerBundledFonts() {
        guard !didRegister else { return }
        didRegister = true

        var candidateDirs: [URL] = []
        if let bundleRes = Bundle.main.resourceURL {
            candidateDirs.append(bundleRes.appendingPathComponent("Fonts", isDirectory: true))
            candidateDirs.append(bundleRes)
        }
        let cwdFonts = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent("Resources/Fonts", isDirectory: true)
        candidateDirs.append(cwdFonts)

        var seenStems = Set<String>()
        for dir in candidateDirs {
            guard let items = try? FileManager.default.contentsOfDirectory(
                at: dir,
                includingPropertiesForKeys: nil,
                options: [.skipsHiddenFiles]
            ) else { continue }

            for url in items where url.pathExtension.lowercased() == "ttf" {
                let stem = url.deletingPathExtension().lastPathComponent
                guard !seenStems.contains(stem) else { continue }
                seenStems.insert(stem)

                CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
                if let descriptors = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor],
                   let first = descriptors.first,
                   let psName = CTFontDescriptorCopyAttribute(first, kCTFontNameAttribute) as? String {
                    postScriptNamesByStem[stem] = psName
                }
            }
        }
    }

    public static var loadedFontSummary: [(stem: String, postScriptName: String)] {
        postScriptNamesByStem
            .map { (stem: $0.key, postScriptName: $0.value) }
            .sorted { $0.stem < $1.stem }
    }

    public static func serif(_ size: CGFloat, italic: Bool = false) -> Font {
        let stem = italic ? "InstrumentSerif-Italic" : "InstrumentSerif-Regular"
        if let psName = postScriptNamesByStem[stem] {
            return .custom(psName, size: size)
        }
        return italic
            ? .system(size: size, weight: .regular, design: .serif).italic()
            : .system(size: size, weight: .regular, design: .serif)
    }

    public static func heading(_ size: CGFloat, weight: HeadingWeight = .bold) -> Font {
        if let psName = postScriptNamesByStem[weight.stem] {
            return .custom(psName, size: size)
        }
        return .system(size: size, weight: weight.systemWeight, design: .rounded)
    }

    public static func body(_ size: CGFloat, weight: BodyWeight = .regular) -> Font {
        if let psName = postScriptNamesByStem[weight.stem] {
            return .custom(psName, size: size)
        }
        return .system(size: size, weight: weight.systemWeight, design: .default)
    }

    public static func mono(_ size: CGFloat, weight: Font.Weight = .medium) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }
}

public extension Color {
    init(hex: String) {
        let clean = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: clean).scanHexInt64(&int)
        let r, g, b: UInt64
        switch clean.count {
        case 6:
            (r, g, b) = ((int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF)
        default:
            (r, g, b) = (26, 115, 232)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255.0,
            green: Double(g) / 255.0,
            blue: Double(b) / 255.0,
            opacity: 1.0
        )
    }
}

@MainActor
public enum BrandImage {
    private static var cache: [String: NSImage] = [:]

    public static func load(named name: String) -> NSImage? {
        if let cached = cache[name] {
            return cached
        }

        let candidates: [URL?] = [
            Bundle.main.resourceURL?.appendingPathComponent("Images/\(name).png"),
            Bundle.main.url(forResource: name, withExtension: "png", subdirectory: "Images"),
            URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
                .appendingPathComponent("Resources/Images/\(name).png")
        ]

        for candidate in candidates.compactMap({ $0 }) {
            if let img = NSImage(contentsOf: candidate) {
                cache[name] = img
                return img
            }
        }
        return nil
    }

    /// Returns a transparent-background template monogram extracted from logo.png.
    public static func loadMonogramMask() -> NSImage? {
        if let cached = cache["__monogram_template__"] {
            return cached
        }
        guard let src = load(named: "logo"),
              let tiff = src.tiffRepresentation,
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

        for i in stride(from: 0, to: rgba.count, by: 4) {
            let r = Double(rgba[i]) / 255.0
            let g = Double(rgba[i + 1]) / 255.0
            let b = Double(rgba[i + 2]) / 255.0
            let a = Double(rgba[i + 3]) / 255.0
            let lum = 0.299 * r + 0.587 * g + 0.114 * b
            let rawAlpha = min(1.0, max(0.0, (0.82 - lum) / 0.57)) * a
            let outA = UInt8((rawAlpha * 255.0).rounded())
            rgba[i] = 0
            rgba[i + 1] = 0
            rgba[i + 2] = 0
            rgba[i + 3] = outA
        }

        guard let maskedCG = ctx.makeImage() else { return nil }
        let result = NSImage(cgImage: maskedCG, size: NSSize(width: w, height: h))
        result.isTemplate = true
        cache["__monogram_template__"] = result
        return result
    }
}
