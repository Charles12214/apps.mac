import SwiftUI
import AppKit

public enum CardLayoutStyle: String, CaseIterable, Sendable {
    case grid
    case list
}

public struct AppCardView: View {
    public let app: ManagedApp
    public let status: AppRuntimeStatus
    public let layoutStyle: CardLayoutStyle
    public let onPrimaryAction: () -> Void
    public let onReinstall: () -> Void
    public let onCancel: () -> Void
    public let onRevealInFinder: () -> Void
    public let onUninstall: () -> Void
    public let onInspectDetails: () -> Void

    @State private var isHovered: Bool = false
    @State private var isPrimaryHovered: Bool = false
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.openURL) private var openURL

    private var accentColor: Color { Color(hex: app.accentHex) }
    private var hairlineColor: Color {
        colorScheme == .dark ? Color.white.opacity(0.12) : Color.black.opacity(0.09)
    }

    public init(
        app: ManagedApp,
        status: AppRuntimeStatus,
        layoutStyle: CardLayoutStyle = .grid,
        onPrimaryAction: @escaping () -> Void,
        onReinstall: @escaping () -> Void,
        onCancel: @escaping () -> Void,
        onRevealInFinder: @escaping () -> Void,
        onUninstall: @escaping () -> Void,
        onInspectDetails: @escaping () -> Void
    ) {
        self.app = app
        self.status = status
        self.layoutStyle = layoutStyle
        self.onPrimaryAction = onPrimaryAction
        self.onReinstall = onReinstall
        self.onCancel = onCancel
        self.onRevealInFinder = onRevealInFinder
        self.onUninstall = onUninstall
        self.onInspectDetails = onInspectDetails
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Signature Top Hairline Strip
            topMetaStrip
            Rectangle()
                .fill(hairlineColor)
                .frame(height: 1)

            // Main Card Body
            if layoutStyle == .grid {
                gridBody
            } else {
                listBody
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(cardFill)
                .shadow(
                    color: Color.black.opacity(colorScheme == .dark ? (isHovered ? 0.35 : 0.18) : (isHovered ? 0.08 : 0.03)),
                    radius: isHovered ? 14 : 6,
                    y: isHovered ? 4 : 2
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(isHovered ? accentColor.opacity(0.55) : hairlineColor, lineWidth: 1)
        )
        .contentShape(Rectangle())
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.14)) {
                isHovered = hovering
            }
        }
    }

    private var topMetaStrip: some View {
        HStack {
            topVersionLabel

            Spacer()

            Button {
                openURL(status.latestRelease?.htmlUrl ?? app.githubRepositoryURL)
            } label: {
                HStack(spacing: 4) {
                    Text("GITHUB")
                        .tracking(0.8)
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 9, weight: .bold))
                }
                .font(BrandFonts.mono(10.5, weight: .semibold))
                .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .help("Open release on GitHub")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
    }

    @ViewBuilder
    private var topVersionLabel: some View {
        if status.hasUpdate, let local = status.installedVersion {
            Text("V\(local) -> V\(displayLatestVersion)")
                .font(BrandFonts.mono(10.5, weight: .bold))
                .tracking(0.6)
                .foregroundStyle(Color(hex: "F59E0B"))
        } else if status.isInstalled {
            Text("V\(status.installedVersion ?? displayLatestVersion)")
                .font(BrandFonts.mono(10.5, weight: .bold))
                .tracking(0.6)
                .foregroundStyle(accentColor)
        } else {
            Text("V\(displayLatestVersion)")
                .font(BrandFonts.mono(10.5, weight: .semibold))
                .tracking(0.6)
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - Grid Card Body

    private var gridBody: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                appIconView(size: 48, cornerRadius: 10)
                    .onTapGesture(perform: onInspectDetails)

                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .center, spacing: 7) {
                        splitTitleView(size: 18)
                        byStudioTag
                    }

                    Text(app.subtitle)
                        .font(BrandFonts.body(13, weight: .medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 0)
            }

            if !status.isInstalled {
                availableToInstallBadge

                VStack(alignment: .leading, spacing: 4) {
                    if let size = status.dmgAsset?.size, size > 0 {
                        Text("Download size: \(formatBytes(size))")
                            .font(BrandFonts.body(12.5, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                    Text(app.tagline)
                        .font(BrandFonts.body(13, weight: .regular))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    Text(app.tagline)
                        .font(BrandFonts.body(13.5, weight: .regular))
                        .foregroundStyle(.primary.opacity(0.9))
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)

                    Text("Last updated: \(formattedPublishedDate ?? "Latest release")")
                        .font(BrandFonts.body(12, weight: .regular))
                        .foregroundStyle(.secondary)
                }
            }

            if status.isBusy {
                progressBanner
            } else if case .failed(let message) = status.phase {
                errorBanner(message: message)
            }

            Spacer(minLength: 2)

            actionRow(isFullWidthPrimary: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    // MARK: - List Row Body

    private var listBody: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 16) {
                appIconView(size: 56, cornerRadius: 12)
                    .onTapGesture(perform: onInspectDetails)

                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 8) {
                        splitTitleView(size: 19)
                        byStudioTag
                        if !status.isInstalled {
                            availableToInstallBadge
                        }
                    }

                    Text(app.tagline)
                        .font(BrandFonts.body(13.5, weight: .regular))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)

                    HStack(spacing: 14) {
                        if let size = status.dmgAsset?.size, size > 0, !status.isInstalled {
                            Text("Download size: \(formatBytes(size))")
                                .font(BrandFonts.body(12, weight: .medium))
                                .foregroundStyle(.secondary)
                        } else if let installedURL = status.installedURL {
                            Text(abbreviatedPath(installedURL.path))
                                .font(BrandFonts.mono(11, weight: .regular))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }

                        if let date = formattedPublishedDate {
                            Text("Last updated: \(date)")
                                .font(BrandFonts.body(12, weight: .regular))
                                .foregroundStyle(.tertiary)
                        }
                    }
                }

                Spacer(minLength: 12)

                if !status.isBusy {
                    actionRow(isFullWidthPrimary: false)
                }
            }

            if status.isBusy {
                progressBanner
            } else if case .failed(let message) = status.phase {
                errorBanner(message: message)
            }
        }
        .padding(16)
    }

    // MARK: - Shared Pieces

    private var cardFill: Color {
        colorScheme == .dark ? Color(hex: "16171A") : Color.white
    }

    private func splitTitleView(size: CGFloat) -> some View {
        HStack(spacing: 0) {
            Text(app.displayBaseName)
                .foregroundStyle(.primary)
            if !app.displaySuffix.isEmpty {
                Text(app.displaySuffix)
                    .foregroundStyle(accentColor)
            }
        }
        .font(BrandFonts.heading(size, weight: .bold))
        .lineLimit(1)
    }

    private var byStudioTag: some View {
        Text("BY APPS.MAC")
            .font(BrandFonts.mono(9, weight: .bold))
            .tracking(0.6)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .overlay(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .stroke(Color.primary.opacity(0.22), lineWidth: 1)
            )
    }

    private var availableToInstallBadge: some View {
        Text("AVAILABLE TO INSTALL")
            .font(BrandFonts.mono(9.5, weight: .semibold))
            .tracking(0.7)
            .foregroundStyle(accentColor)
            .padding(.horizontal, 8)
            .padding(.vertical, 3.5)
            .background(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(accentColor.opacity(0.08))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .stroke(accentColor.opacity(0.35), lineWidth: 1)
            )
    }

    @ViewBuilder
    private func appIconView(size: CGFloat, cornerRadius: CGFloat) -> some View {
        if let nsImg = BrandImage.load(named: app.iconResourceName) {
            Image(nsImage: nsImg)
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: .fit)
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .stroke(hairlineColor, lineWidth: 1)
                )
        } else {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(accentColor.gradient)
                .frame(width: size, height: size)
                .overlay(
                    Text(String(app.name.prefix(1)))
                        .font(BrandFonts.heading(size * 0.42, weight: .bold))
                        .foregroundStyle(.white)
                )
        }
    }

    private func actionRow(isFullWidthPrimary: Bool) -> some View {
        HStack(spacing: 8) {
            if !status.isBusy {
                primaryButton(isFullWidth: isFullWidthPrimary)
            }

            overflowMenuButton
        }
    }

    private func primaryButton(isFullWidth: Bool) -> some View {
        let label: String
        let isSolidAccent: Bool

        if status.hasUpdate {
            label = "UPDATE TO V\(displayLatestVersion)"
            isSolidAccent = true
        } else if status.isInstalled {
            label = "OPEN"
            isSolidAccent = false
        } else {
            label = "INSTALL"
            isSolidAccent = true
        }

        let fillColor: Color = if isSolidAccent {
            isPrimaryHovered ? accentColor.opacity(0.88) : accentColor
        } else {
            isPrimaryHovered ? Color.primary.opacity(0.08) : Color.clear
        }

        let borderColor: Color = if isSolidAccent {
            accentColor
        } else {
            Color.primary.opacity(isPrimaryHovered ? 0.45 : 0.22)
        }

        return Button(action: onPrimaryAction) {
            Text(label)
                .font(BrandFonts.mono(11.5, weight: .semibold))
                .tracking(0.9)
                .foregroundStyle(isSolidAccent ? .white : .primary)
                .frame(maxWidth: isFullWidth ? .infinity : nil)
                .padding(.horizontal, isFullWidth ? 12 : 22)
                .frame(height: 34)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(fillColor)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .stroke(borderColor, lineWidth: 1)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.12)) {
                isPrimaryHovered = hovering
            }
        }
    }

    private var overflowMenuButton: some View {
        Menu {
            Button("Release Notes & Details", action: onInspectDetails)
            Divider()
            Button(status.isInstalled ? "Reinstall Latest (v\(displayLatestVersion))" : "Install v\(displayLatestVersion)", action: onReinstall)
            if status.isInstalled {
                Button("Reveal in Finder", action: onRevealInFinder)
            }
            Divider()
            Button("Open Website (appsdotmac.dev)") {
                openURL(app.websiteURL)
            }
            Button("View GitHub Repository") {
                openURL(app.githubRepositoryURL)
            }
            if let releaseURL = status.latestRelease?.htmlUrl {
                Button("Open Latest GitHub Release") {
                    openURL(releaseURL)
                }
            }
            if status.isInstalled {
                Divider()
                Button("Move to Trash", role: .destructive, action: onUninstall)
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(width: 34, height: 34)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Color.clear)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .stroke(Color.primary.opacity(0.22), lineWidth: 1)
                )
                .contentShape(Rectangle())
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("More options for \(app.name)")
    }

    @ViewBuilder
    private var progressBanner: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                switch status.phase {
                case .downloading(let progress, let written, let total):
                    let pct = Int(round(progress * 100))
                    Text("Downloading… \(pct)%")
                        .font(BrandFonts.body(12.5, weight: .semiBold))
                    Spacer()
                    Text("\(formatBytes(written)) / \(total > 0 ? formatBytes(total) : "...")")
                        .font(BrandFonts.mono(10.5, weight: .medium))
                        .foregroundStyle(.secondary)
                    Button("Cancel", action: onCancel)
                        .font(BrandFonts.mono(10.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .buttonStyle(.plain)
                case .mounting:
                    Text("Mounting disk image…")
                        .font(BrandFonts.body(12.5, weight: .semiBold))
                    Spacer()
                case .installing:
                    Text("Installing to Applications…")
                        .font(BrandFonts.body(12.5, weight: .semiBold))
                    Spacer()
                default:
                    EmptyView()
                }
            }

            if case .downloading(let progress, _, let total) = status.phase, total > 0 {
                ProgressView(value: progress)
                    .progressViewStyle(.linear)
                    .tint(accentColor)
            } else {
                ProgressView()
                    .progressViewStyle(.linear)
                    .tint(accentColor)
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(accentColor.opacity(0.08))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .stroke(accentColor.opacity(0.25), lineWidth: 1)
        )
    }

    private func errorBanner(message: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 12))
                .foregroundStyle(.orange)
            Text(message)
                .font(BrandFonts.body(12, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(2)
            Spacer()
            Button("RETRY", action: onReinstall)
                .font(BrandFonts.mono(10.5, weight: .bold))
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .tint(accentColor)
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(Color.orange.opacity(0.1))
        )
    }

    private var displayLatestVersion: String {
        status.latestVersionString ?? app.fallbackVersion
    }

    private var formattedPublishedDate: String? {
        guard let raw = status.latestRelease?.publishedAt else { return nil }
        let iso = ISO8601DateFormatter()
        guard let date = iso.date(from: raw) else { return nil }
        let df = DateFormatter()
        df.dateFormat = "MMM d, yyyy"
        return df.string(from: date)
    }

    private func formatBytes(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }

    private func abbreviatedPath(_ path: String) -> String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        if path.hasPrefix(home) {
            return "~" + path.dropFirst(home.count)
        }
        return path
    }
}
