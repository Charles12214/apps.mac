import Foundation

public struct ManagedApp: Identifiable, Sendable {
    public let id: String
    public let name: String
    public let subtitle: String
    public let category: String
    public let tagline: String
    public let description: String
    public let highlights: [String]
    public let bundleIdentifier: String
    public let appBundleName: String
    public let githubOwner: String
    public let githubRepo: String
    public let iconResourceName: String
    public let accentHex: String
    public let websiteURL: URL
    public let fallbackVersion: String

    public var githubRepositoryURL: URL {
        URL(string: "https://github.com/\(githubOwner)/\(githubRepo)")!
    }

    public var latestReleaseAPIURL: URL {
        URL(string: "https://api.github.com/repos/\(githubOwner)/\(githubRepo)/releases/latest")!
    }

    public var displayBaseName: String {
        name.hasSuffix(".mac") ? String(name.dropLast(4)) : name
    }

    public var displaySuffix: String {
        name.hasSuffix(".mac") ? ".mac" : ""
    }

    public static let catalog: [ManagedApp] = [
        ManagedApp(
            id: "workspace",
            name: "Workspace.mac",
            subtitle: "Native Google Workspace Client",
            category: "Productivity",
            tagline: "All 18 Google Workspace apps, Offline Docs, Sheets & Slides, and 4-pane split-screen in a fast native WebKit client.",
            description: "Replace dozens of heavy browser tabs with a calm, distraction-free native macOS workspace. Includes Clean-Room OfflineSuite support for Google Docs, Sheets & Slides, multi-account isolation, saved multi-app groups, and ambient local weather.",
            highlights: [
                "18 Google Workspace apps & Gemini in one lightweight shell",
                "Up to 4-pane multitasking split screen with saved groups",
                "Offline Docs, Sheets & Slides support with local sync detection",
                "Isolated persistent sessions for up to 5 Google accounts"
            ],
            bundleIdentifier: "com.workspacemac.app",
            appBundleName: "Workspace.mac.app",
            githubOwner: "Charles12214",
            githubRepo: "Workspace.mac-public",
            iconResourceName: "workspace-icon",
            accentHex: "1A73E8",
            websiteURL: URL(string: "https://appsdotmac.dev/workspace")!,
            fallbackVersion: "1.3.2.1"
        ),
        ManagedApp(
            id: "playback",
            name: "Playback.mac",
            subtitle: "Liquid-Glass Live Lyrics HUD",
            category: "Music & Audio",
            tagline: "Floating liquid-glass time-synced lyrics overlay & desktop widget for Apple Music and Spotify.",
            description: "Keep time-synced lyrics floating unobtrusively over any workspace or pinned to your desktop. Powered by AppleScript playback polling, LRCLIB synced LRC lookup, smooth ambient wave playheads, and artwork-reactive glass tinting.",
            highlights: [
                "Live time-synced lyrics with click-to-seek for Apple Music & Spotify",
                "Floating glass HUD & click-through desktop lyrics styles",
                "Adaptive glass tinting sampled from active album artwork",
                "Ultra-low CPU footprint running natively from your menu bar"
            ],
            bundleIdentifier: "com.appsdotmac.playback",
            appBundleName: "Playback.app",
            githubOwner: "Charles12214",
            githubRepo: "Playback.mac",
            iconResourceName: "playback-icon",
            accentHex: "AF52DE",
            websiteURL: URL(string: "https://appsdotmac.dev/playback")!,
            fallbackVersion: "1.1.0"
        )
    ]
}

public struct GitHubAsset: Codable, Sendable, Equatable {
    public let name: String
    public let size: Int64
    public let browserDownloadUrl: URL

    enum CodingKeys: String, CodingKey {
        case name
        case size
        case browserDownloadUrl = "browser_download_url"
    }
}

public struct GitHubRelease: Codable, Sendable, Equatable {
    public let tagName: String
    public let name: String?
    public let body: String?
    public let htmlUrl: URL
    public let publishedAt: String?
    public let assets: [GitHubAsset]

    enum CodingKeys: String, CodingKey {
        case tagName = "tag_name"
        case name
        case body
        case htmlUrl = "html_url"
        case publishedAt = "published_at"
        case assets
    }
}

public enum InstallPhase: Equatable, Sendable {
    case idle
    case downloading(progress: Double, bytesWritten: Int64, totalBytes: Int64)
    case mounting
    case installing
    case failed(message: String)

    public var isBusy: Bool {
        switch self {
        case .downloading, .mounting, .installing:
            return true
        case .idle, .failed:
            return false
        }
    }
}

public struct AppRuntimeStatus: Sendable {
    public var installedURL: URL? = nil
    public var installedVersion: String? = nil
    public var latestRelease: GitHubRelease? = nil
    public var phase: InstallPhase = .idle

    public init(
        installedURL: URL? = nil,
        installedVersion: String? = nil,
        latestRelease: GitHubRelease? = nil,
        phase: InstallPhase = .idle
    ) {
        self.installedURL = installedURL
        self.installedVersion = installedVersion
        self.latestRelease = latestRelease
        self.phase = phase
    }

    public var isInstalled: Bool {
        installedURL != nil
    }

    public var latestVersionString: String? {
        latestRelease.map { VersionComparator.normalized($0.tagName) }
    }

    public var hasUpdate: Bool {
        guard let installed = installedVersion, let remote = latestVersionString else {
            return false
        }
        return VersionComparator.isNewer(remote, than: installed)
    }

    public var isBusy: Bool {
        phase.isBusy
    }

    public var dmgAsset: GitHubAsset? {
        latestRelease?.assets.first { $0.name.lowercased().hasSuffix(".dmg") }
    }
}

public enum VersionComparator {
    public static func normalized(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        while s.hasPrefix("v") || s.hasPrefix("V") {
            s.removeFirst()
        }
        return s
    }

    public static func isNewer(_ remote: String, than local: String) -> Bool {
        let rParts = numericSegments(remote)
        let lParts = numericSegments(local)
        let maxCount = max(rParts.count, lParts.count)
        for i in 0..<maxCount {
            let rv = i < rParts.count ? rParts[i] : 0
            let lv = i < lParts.count ? lParts[i] : 0
            if rv != lv {
                return rv > lv
            }
        }
        return false
    }

    private static func numericSegments(_ version: String) -> [Int] {
        normalized(version)
            .split(whereSeparator: { $0 == "." || $0 == "-" || $0 == "_" })
            .map { part in
                let digits = part.prefix(while: { $0.isNumber })
                return Int(digits) ?? 0
            }
    }
}
