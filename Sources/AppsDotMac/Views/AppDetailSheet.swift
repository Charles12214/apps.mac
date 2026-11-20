import SwiftUI

public struct AppDetailSheet: View {
    public let app: ManagedApp
    @ObservedObject public var manager: AppInstallManager
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    private var status: AppRuntimeStatus { manager.status(for: app) }
    private var accentColor: Color { Color(hex: app.accentHex) }

    public init(app: ManagedApp, manager: AppInstallManager) {
        self.app = app
        self.manager = manager
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Sheet Header
            HStack(spacing: 16) {
                if let img = BrandImage.load(named: app.iconResourceName) {
                    Image(nsImage: img)
                        .resizable()
                        .interpolation(.high)
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 58, height: 58)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text(app.name)
                            .font(BrandFonts.heading(22, weight: .bold))
                        Text("v\(status.latestVersionString ?? app.fallbackVersion)")
                            .font(BrandFonts.mono(11, weight: .semibold))
                            .foregroundStyle(accentColor)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(accentColor.opacity(0.12)))
                    }
                    Text(app.subtitle)
                        .font(BrandFonts.body(14, weight: .medium))
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 20))
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
            }
            .padding(22)

            Divider().opacity(0.4)

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    // Description & Highlights
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Overview")
                            .font(BrandFonts.heading(15, weight: .bold))
                        Text(app.description)
                            .font(BrandFonts.body(14, weight: .regular))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)

                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(app.highlights, id: \.self) { point in
                                HStack(alignment: .top, spacing: 8) {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.system(size: 12))
                                        .foregroundStyle(accentColor)
                                        .padding(.top, 2)
                                    Text(point)
                                        .font(BrandFonts.body(13.5, weight: .regular))
                                        .foregroundStyle(.primary.opacity(0.9))
                                }
                            }
                        }
                        .padding(.top, 4)
                    }

                    Divider().opacity(0.35)

                    // Release Notes
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Latest Release Notes")
                                .font(BrandFonts.heading(15, weight: .bold))
                            Spacer()
                            if let dateStr = formattedPublishedDate {
                                Text("Published \(dateStr)")
                                    .font(BrandFonts.mono(11, weight: .regular))
                                    .foregroundStyle(.tertiary)
                            }
                        }

                        if let notes = status.latestRelease?.body, !notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            Text(notes)
                                .font(BrandFonts.body(13.5, weight: .regular))
                                .foregroundStyle(.secondary)
                                .textSelection(.enabled)
                                .padding(14)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .fill(Color.primary.opacity(0.04))
                                )
                        } else {
                            Text("Release notes will appear once fetched from GitHub Releases.")
                                .font(BrandFonts.body(13.5, weight: .regular))
                                .foregroundStyle(.tertiary)
                        }
                    }

                    // Metadata Grid
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Package Details")
                            .font(BrandFonts.heading(15, weight: .bold))
                        detailRow(label: "Bundle ID", value: app.bundleIdentifier)
                        detailRow(label: "Installed Version", value: status.installedVersion.map { "v\($0)" } ?? "Not installed")
                        detailRow(label: "Location", value: status.installedURL?.path ?? "Will install to Applications")
                        if let dmg = status.dmgAsset {
                            detailRow(
                                label: "Installer Asset",
                                value: "\(dmg.name) (\(ByteCountFormatter.string(fromByteCount: dmg.size, countStyle: .file)))"
                            )
                        }
                    }
                }
                .padding(22)
            }

            Divider().opacity(0.4)

            // Footer Actions
            HStack(spacing: 10) {
                Button("Website") {
                    openURL(app.websiteURL)
                }
                .buttonStyle(.bordered)

                Button("GitHub Repo") {
                    openURL(app.githubRepositoryURL)
                }
                .buttonStyle(.bordered)

                Spacer()

                if status.isInstalled {
                    Button(status.hasUpdate ? "Update App" : "Reinstall") {
                        Task { await manager.installOrUpdate(app) }
                    }
                    .buttonStyle(.bordered)
                    .disabled(status.isBusy)

                    Button("Open App") {
                        manager.openApp(app)
                        dismiss()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(accentColor)
                } else {
                    Button(status.isBusy ? "Installing…" : "Install App") {
                        Task { await manager.installOrUpdate(app) }
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(accentColor)
                    .disabled(status.isBusy)
                }
            }
            .padding(18)
        }
        .frame(width: 600, height: 540)
    }

    private func detailRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(BrandFonts.body(13, weight: .semiBold))
                .foregroundStyle(.secondary)
                .frame(width: 130, alignment: .leading)
            Text(value)
                .font(BrandFonts.mono(11.5, weight: .regular))
                .foregroundStyle(.primary)
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer()
        }
    }

    private var formattedPublishedDate: String? {
        guard let raw = status.latestRelease?.publishedAt else { return nil }
        let iso = ISO8601DateFormatter()
        guard let date = iso.date(from: raw) else { return nil }
        let df = DateFormatter()
        df.dateStyle = .medium
        df.timeStyle = .none
        return df.string(from: date)
    }
}
