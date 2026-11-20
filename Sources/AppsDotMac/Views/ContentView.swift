import SwiftUI
import AppKit

public enum LauncherTab: String, CaseIterable, Identifiable {
    case library = "Library"
    case updates = "Updates"
    case settings = "Settings"

    public var id: String { rawValue }

    public var icon: String {
        switch self {
        case .library: return "square.grid.2x2.fill"
        case .updates: return "arrow.down.circle.fill"
        case .settings: return "gearshape.fill"
        }
    }
}

public enum AppearanceMode: String, CaseIterable, Identifiable {
    case system = "System"
    case light = "Light"
    case dark = "Dark"

    public var id: String { rawValue }

    public var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    @MainActor
    public func applyToApp() {
        switch self {
        case .system:
            NSApp.appearance = nil
        case .light:
            NSApp.appearance = NSAppearance(named: .aqua)
        case .dark:
            NSApp.appearance = NSAppearance(named: .darkAqua)
        }
    }
}

public enum AppSortOption: String, CaseIterable, Identifiable {
    case nameAZ = "Name (A–Z)"
    case status = "Status"
    case recentlyUpdated = "Recently Updated"

    public var id: String { rawValue }
}

public struct ContentView: View {
    @ObservedObject private var manager = AppInstallManager.shared
    @AppStorage("appsdotmac_appearance") private var appearanceRaw: String = AppearanceMode.system.rawValue

    @State private var selectedTab: LauncherTab = .library
    @State private var selectedAppForDetail: ManagedApp? = nil
    @State private var searchText: String = ""
    @State private var sortOption: AppSortOption = .nameAZ
    @State private var layoutStyle: CardLayoutStyle = .grid

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.openURL) private var openURL

    private var appearanceMode: AppearanceMode {
        AppearanceMode(rawValue: appearanceRaw) ?? .system
    }

    private var hairlineColor: Color {
        colorScheme == .dark ? Color.white.opacity(0.11) : Color.black.opacity(0.08)
    }

    private var controlSurface: Color {
        colorScheme == .dark ? Color(hex: "16171A") : Color.white
    }

    public init() {}

    public var body: some View {
        ZStack(alignment: .bottom) {
            HStack(spacing: 0) {
                sidebarView
                Rectangle()
                    .fill(hairlineColor)
                    .frame(width: 1)
                mainCanvasView
            }

            if let notice = manager.globalNotice {
                noticePill(notice)
                    .padding(.bottom, 44)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: manager.globalNotice)
        .ignoresSafeArea(.container, edges: .top)
        .frame(minWidth: 880, minHeight: 600)
        .preferredColorScheme(appearanceMode.colorScheme)
        .onChange(of: appearanceRaw) { _, _ in
            appearanceMode.applyToApp()
        }
        .sheet(item: $selectedAppForDetail) { app in
            AppDetailSheet(app: app, manager: manager)
        }
        .task {
            appearanceMode.applyToApp()
            await manager.refreshAll()
        }
    }

    // MARK: - Sidebar

    private var sidebarView: some View {
        ZStack {
            VisualEffectView(material: .sidebar, blendingMode: .behindWindow)

            VStack(alignment: .leading, spacing: 18) {
                // Brand Lockup (with top clearance for macOS traffic lights)
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 10) {
                        if let mono = BrandImage.loadMonogramMask() {
                            ZStack {
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(Color.primary.opacity(colorScheme == .dark ? 0.1 : 0.06))
                                    .frame(width: 34, height: 34)
                                Image(nsImage: mono)
                                    .resizable()
                                    .renderingMode(.template)
                                    .aspectRatio(contentMode: .fit)
                                    .frame(width: 22, height: 22)
                                    .foregroundStyle(.primary)
                            }
                        }

                        HStack(spacing: 0) {
                            Text("apps")
                                .font(BrandFonts.heading(20, weight: .extraBold))
                            Text(".")
                                .font(BrandFonts.heading(20, weight: .extraBold))
                                .foregroundStyle(Color(hex: "1A73E8"))
                            Text("mac")
                                .font(BrandFonts.heading(20, weight: .extraBold))
                        }
                    }

                    Text("Never too many apps.")
                        .font(BrandFonts.serif(15, italic: true))
                        .foregroundStyle(.secondary)

                    Text("MACOS APP SUITE")
                        .font(BrandFonts.mono(9.5, weight: .semibold))
                        .tracking(1.1)
                        .foregroundStyle(.tertiary)
                        .padding(.top, 1)
                }
                .padding(.horizontal, 16)
                .padding(.top, 46)

                // Navigation Tabs
                VStack(spacing: 4) {
                    ForEach(LauncherTab.allCases) { tab in
                        sidebarButton(for: tab)
                    }
                }
                .padding(.horizontal, 10)

                Spacer()

                // Suite Summary & Studio Links
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("INSTALLED SUITE")
                            .font(BrandFonts.mono(10, weight: .semibold))
                            .tracking(0.8)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("\(manager.countInstalled)/\(manager.apps.count)")
                            .font(BrandFonts.mono(11, weight: .bold))
                            .foregroundStyle(.primary)
                    }

                    if let checked = manager.lastCheckedAt {
                        Text("Checked \(checked.formatted(date: .omitted, time: .shortened))")
                            .font(BrandFonts.body(11.5, weight: .regular))
                            .foregroundStyle(.tertiary)
                    } else {
                        Text("Checking GitHub releases…")
                            .font(BrandFonts.body(11.5, weight: .regular))
                            .foregroundStyle(.tertiary)
                    }

                    Rectangle()
                        .fill(hairlineColor)
                        .frame(height: 1)

                    HStack(spacing: 12) {
                        Button("appsdotmac.dev") {
                            openURL(URL(string: "https://appsdotmac.dev")!)
                        }
                        .font(BrandFonts.body(12, weight: .semiBold))
                        .foregroundStyle(Color(hex: "1A73E8"))
                        .buttonStyle(.plain)

                        Spacer()

                        Button("GitHub") {
                            openURL(URL(string: "https://github.com/Charles12214")!)
                        }
                        .font(BrandFonts.body(12, weight: .medium))
                        .foregroundStyle(.secondary)
                        .buttonStyle(.plain)
                    }
                }
                .padding(14)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.primary.opacity(colorScheme == .dark ? 0.05 : 0.035))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(hairlineColor, lineWidth: 1)
                )
                .padding(.horizontal, 12)
                .padding(.bottom, 14)
            }
        }
        .frame(width: 232)
    }

    private func sidebarButton(for tab: LauncherTab) -> some View {
        let isSelected = selectedTab == tab
        return Button {
            withAnimation(.easeOut(duration: 0.14)) {
                selectedTab = tab
            }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: tab.icon)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(isSelected ? Color(hex: "1A73E8") : .secondary)
                    .frame(width: 20)

                Text(tab.rawValue)
                    .font(BrandFonts.heading(14, weight: isSelected ? .semiBold : .medium))
                    .foregroundStyle(isSelected ? .primary : .secondary)

                Spacer()

                if tab == .updates && manager.countUpdatesAvailable > 0 {
                    Text("\(manager.countUpdatesAvailable)")
                        .font(BrandFonts.mono(10.5, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Color(hex: "F59E0B")))
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8.5)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(isSelected ? Color(hex: "1A73E8").opacity(colorScheme == .dark ? 0.18 : 0.11) : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(isSelected ? Color(hex: "1A73E8").opacity(0.28) : Color.clear, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Main Canvas

    private var mainCanvasView: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .topTrailing) {
                backgroundSurface

                ScrollView(.vertical, showsIndicators: true) {
                    VStack(alignment: .leading, spacing: 22) {
                        switch selectedTab {
                        case .library:
                            libraryContent
                        case .updates:
                            updatesContent
                        case .settings:
                            settingsContent
                        }
                    }
                    .padding(.horizontal, 30)
                    .padding(.top, 34)
                    .padding(.bottom, 28)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            bottomStatusBar
        }
    }

    private var backgroundSurface: some View {
        ZStack(alignment: .topTrailing) {
            (colorScheme == .dark ? Color(hex: "111214") : Color(nsColor: .windowBackgroundColor))

            RadialGradient(
                colors: [
                    Color(hex: "1A73E8").opacity(colorScheme == .dark ? 0.10 : 0.05),
                    Color(hex: "AF52DE").opacity(colorScheme == .dark ? 0.05 : 0.025),
                    .clear
                ],
                center: .topTrailing,
                startRadius: 20,
                endRadius: 540
            )
            .ignoresSafeArea()
        }
    }

    // MARK: - Library Tab

    private var filteredSortedApps: [ManagedApp] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let filtered = manager.apps.filter { app in
            guard !query.isEmpty else { return true }
            return app.name.lowercased().contains(query)
                || app.subtitle.lowercased().contains(query)
                || app.tagline.lowercased().contains(query)
                || app.category.lowercased().contains(query)
        }

        return filtered.sorted { lhs, rhs in
            switch sortOption {
            case .nameAZ:
                return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
            case .status:
                let rankL = statusSortRank(manager.status(for: lhs))
                let rankR = statusSortRank(manager.status(for: rhs))
                if rankL != rankR { return rankL < rankR }
                return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
            case .recentlyUpdated:
                let dateL = publishedDate(for: lhs) ?? .distantPast
                let dateR = publishedDate(for: rhs) ?? .distantPast
                if dateL != dateR { return dateL > dateR }
                return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
            }
        }
    }

    private func statusSortRank(_ st: AppRuntimeStatus) -> Int {
        if st.hasUpdate { return 0 }
        if st.isInstalled { return 1 }
        return 2
    }

    private func publishedDate(for app: ManagedApp) -> Date? {
        guard let raw = manager.status(for: app).latestRelease?.publishedAt else { return nil }
        return ISO8601DateFormatter().date(from: raw)
    }

    private var libraryContent: some View {
        VStack(alignment: .leading, spacing: 20) {
            // Studio Editorial Header
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("Your Mac,")
                        .font(BrandFonts.heading(32, weight: .bold))
                    Text("effortlessly updated.")
                        .font(BrandFonts.serif(38, italic: true))
                        .foregroundStyle(Color(hex: "1A73E8"))
                }

                Text("Install, launch, and keep every native utility in the apps.mac suite up to date straight from GitHub Releases.")
                    .font(BrandFonts.body(14.5, weight: .regular))
                    .foregroundStyle(.secondary)
            }

            // Signature Studio Utility Toolbar
            studioToolbar

            let allMatches = filteredSortedApps
            let installedMatches = allMatches.filter { manager.status(for: $0).isInstalled }
            let notInstalledMatches = allMatches.filter { !manager.status(for: $0).isInstalled }

            if allMatches.isEmpty {
                emptySearchState
            } else {
                if !installedMatches.isEmpty {
                    sectionHeader("INSTALLED")
                    cardsCollection(for: installedMatches)
                }

                if !notInstalledMatches.isEmpty {
                    sectionHeader("NOT INSTALLED")
                        .padding(.top, installedMatches.isEmpty ? 0 : 6)
                    cardsCollection(for: notInstalledMatches)
                }
            }

            roadmapCard
                .padding(.top, 4)
        }
    }

    private var studioToolbar: some View {
        HStack(spacing: 10) {
            // Left: Square Refresh + Optional Update All
            Button {
                Task { await manager.refreshAll() }
            } label: {
                Group {
                    if manager.isRefreshing {
                        ProgressView()
                            .scaleEffect(0.55)
                    } else {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 12.5, weight: .medium))
                    }
                }
                .foregroundStyle(.secondary)
                .frame(width: 32, height: 32)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(controlSurface)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .stroke(hairlineColor, lineWidth: 1)
                )
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(manager.isRefreshing)
            .help("Refresh GitHub releases (Cmd+R)")

            if manager.countUpdatesAvailable > 0 {
                Button {
                    Task { await manager.updateAll() }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(.system(size: 11, weight: .bold))
                        Text("UPDATE ALL (\(manager.countUpdatesAvailable))")
                            .font(BrandFonts.mono(10.5, weight: .bold))
                            .tracking(0.7)
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .frame(height: 32)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(Color(hex: "1A73E8"))
                    )
                }
                .buttonStyle(.plain)
            }

            Spacer(minLength: 8)

            // Right: SORT, Search, Grid/List, Theme Toggle
            HStack(spacing: 8) {
                Text("SORT")
                    .font(BrandFonts.mono(10, weight: .semibold))
                    .tracking(0.8)
                    .foregroundStyle(.tertiary)

                Menu {
                    ForEach(AppSortOption.allCases) { option in
                        Button {
                            sortOption = option
                        } label: {
                            HStack {
                                Text(option.rawValue)
                                if sortOption == option {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 8) {
                        Text(sortOption.rawValue)
                            .font(BrandFonts.body(12.5, weight: .medium))
                            .foregroundStyle(.primary)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 10)
                    .frame(height: 32)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(controlSurface)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .stroke(hairlineColor, lineWidth: 1)
                    )
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()

                // Search Box
                HStack(spacing: 6) {
                    TextField("Search apps", text: $searchText)
                        .textFieldStyle(.plain)
                        .font(BrandFonts.body(12.5, weight: .regular))
                    if !searchText.isEmpty {
                        Button {
                            searchText = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 11))
                                .foregroundStyle(.tertiary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 10)
                .frame(width: 176, height: 32)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(controlSurface)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .stroke(hairlineColor, lineWidth: 1)
                )

                // Connected Grid / List Toggle
                HStack(spacing: 0) {
                    layoutToggleButton(style: .grid, icon: "square.grid.2x2.fill", help: "Grid View")
                    Rectangle()
                        .fill(hairlineColor)
                        .frame(width: 1, height: 32)
                    layoutToggleButton(style: .list, icon: "line.3.horizontal", help: "List View")
                }
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(controlSurface)
                )
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .stroke(hairlineColor, lineWidth: 1)
                )

                // Quick Theme Toggle
                Button {
                    appearanceRaw = (colorScheme == .dark ? AppearanceMode.light : AppearanceMode.dark).rawValue
                } label: {
                    Image(systemName: colorScheme == .dark ? "sun.max" : "moon.stars")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(.secondary)
                        .frame(width: 32, height: 32)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(controlSurface)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .stroke(hairlineColor, lineWidth: 1)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Switch to \(colorScheme == .dark ? "Light" : "Dark") theme")
            }
        }
    }

    private func layoutToggleButton(style: CardLayoutStyle, icon: String, help: String) -> some View {
        let isActive = layoutStyle == style
        return Button {
            withAnimation(.easeOut(duration: 0.14)) {
                layoutStyle = style
            }
        } label: {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(isActive ? (colorScheme == .dark ? .black : .white) : .secondary)
                .frame(width: 32, height: 32)
                .background(isActive ? Color.primary : Color.clear)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(help)
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(BrandFonts.mono(10.5, weight: .semibold))
            .tracking(1.1)
            .foregroundStyle(.secondary)
    }

    @ViewBuilder
    private func cardsCollection(for apps: [ManagedApp]) -> some View {
        if layoutStyle == .grid {
            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: 14),
                    GridItem(.flexible(), spacing: 14)
                ],
                spacing: 14
            ) {
                ForEach(apps) { app in
                    cardView(for: app)
                }
            }
        } else {
            VStack(spacing: 12) {
                ForEach(apps) { app in
                    cardView(for: app)
                }
            }
        }
    }

    private func cardView(for app: ManagedApp) -> some View {
        let st = manager.status(for: app)
        return AppCardView(
            app: app,
            status: st,
            layoutStyle: layoutStyle,
            onPrimaryAction: {
                if st.isInstalled && !st.hasUpdate {
                    manager.openApp(app)
                } else {
                    Task { await manager.installOrUpdate(app) }
                }
            },
            onReinstall: {
                Task { await manager.installOrUpdate(app) }
            },
            onCancel: {
                manager.cancelInstall(for: app)
            },
            onRevealInFinder: {
                manager.revealInFinder(app)
            },
            onUninstall: {
                manager.uninstallApp(app)
            },
            onInspectDetails: {
                selectedAppForDetail = app
            }
        )
    }

    private var emptySearchState: some View {
        VStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 26))
                .foregroundStyle(.tertiary)
            Text("No apps matching \"\(searchText)\"")
                .font(BrandFonts.heading(16, weight: .bold))
            Button("Clear Search") {
                searchText = ""
            }
            .buttonStyle(.bordered)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 44)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(controlSurface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(hairlineColor, lineWidth: 1)
        )
    }

    private var roadmapCard: some View {
        HStack(spacing: 16) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(hex: "1A73E8").opacity(0.16), Color(hex: "AF52DE").opacity(0.16)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 44, height: 44)
                Image(systemName: "moon.stars.fill")
                    .font(.system(size: 18))
                    .foregroundStyle(Color(hex: "1A73E8"))
            }

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text("Coming Next in Workspace.mac V1.3.2")
                        .font(BrandFonts.heading(15, weight: .bold))
                    Text("ROADMAP")
                        .font(BrandFonts.mono(9.5, weight: .bold))
                        .tracking(0.6)
                        .foregroundStyle(Color(hex: "1A73E8"))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .overlay(
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .stroke(Color(hex: "1A73E8").opacity(0.4), lineWidth: 1)
                        )
                }
                Text("Day & night ambient weather atmosphere (cool lunar rays after 7 PM), Google Sheets offline support, and first-load reliability.")
                    .font(BrandFonts.body(13, weight: .regular))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer()
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(controlSurface.opacity(0.75))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                .foregroundStyle(hairlineColor)
        )
    }

    // MARK: - Updates Tab

    private var updatesContent: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("Release")
                            .font(BrandFonts.heading(32, weight: .bold))
                        Text("updates.")
                            .font(BrandFonts.serif(38, italic: true))
                            .foregroundStyle(Color(hex: "1A73E8"))
                    }
                    Text("Directly verified against official GitHub Releases for each apps.mac repository.")
                        .font(BrandFonts.body(14.5, weight: .regular))
                        .foregroundStyle(.secondary)
                }

                Spacer()

                if manager.countUpdatesAvailable > 0 {
                    Button("Update All") {
                        Task { await manager.updateAll() }
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Color(hex: "1A73E8"))
                } else {
                    Button("Check Now") {
                        Task { await manager.refreshAll() }
                    }
                    .buttonStyle(.bordered)
                    .disabled(manager.isRefreshing)
                }
            }

            let pending = manager.appsWithUpdates
            if pending.isEmpty {
                VStack(spacing: 14) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 40))
                        .foregroundStyle(Color(hex: "34C759"))
                    HStack(spacing: 6) {
                        Text("Everything is")
                            .font(BrandFonts.heading(22, weight: .bold))
                        Text("up to date.")
                            .font(BrandFonts.serif(26, italic: true))
                    }
                    Text(manager.countInstalled == 0
                         ? "No apps are installed in Applications yet. Install Workspace.mac or Playback.mac from the Library tab."
                         : "All \(manager.countInstalled) installed apps match the latest published GitHub Releases.")
                        .font(BrandFonts.body(14, weight: .regular))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 420)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 54)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(controlSurface)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(hairlineColor, lineWidth: 1)
                )
            } else {
                VStack(spacing: 12) {
                    ForEach(pending) { app in
                        let st = manager.status(for: app)
                        AppCardView(
                            app: app,
                            status: st,
                            layoutStyle: .list,
                            onPrimaryAction: { Task { await manager.installOrUpdate(app) } },
                            onReinstall: { Task { await manager.installOrUpdate(app) } },
                            onCancel: { manager.cancelInstall(for: app) },
                            onRevealInFinder: { manager.revealInFinder(app) },
                            onUninstall: { manager.uninstallApp(app) },
                            onInspectDetails: { selectedAppForDetail = app }
                        )
                    }
                }
            }
        }
    }

    // MARK: - Settings Tab

    private var settingsContent: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("Studio")
                        .font(BrandFonts.heading(32, weight: .bold))
                    Text("preferences.")
                        .font(BrandFonts.serif(38, italic: true))
                        .foregroundStyle(Color(hex: "1A73E8"))
                }
                Text("Customize appearance, install location, and inspect the bundled apps.mac typography.")
                    .font(BrandFonts.body(14.5, weight: .regular))
                    .foregroundStyle(.secondary)
            }

            VStack(spacing: 14) {
                settingsCard(title: "Appearance") {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Theme")
                                .font(BrandFonts.heading(14, weight: .semiBold))
                            Text("Match macOS appearance or force Light / Dark studio surfaces.")
                                .font(BrandFonts.body(13, weight: .regular))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Picker("Theme", selection: $appearanceRaw) {
                            ForEach(AppearanceMode.allCases) { mode in
                                Text(mode.rawValue).tag(mode.rawValue)
                            }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .frame(width: 220)
                    }
                }

                settingsCard(title: "Installations") {
                    VStack(alignment: .leading, spacing: 14) {
                        Toggle(isOn: $manager.preferUserApplications) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Prefer User Applications Folder (~/Applications)")
                                    .font(BrandFonts.heading(14, weight: .semiBold))
                                Text("When off, apps.mac installs to /Applications when writable.")
                                    .font(BrandFonts.body(13, weight: .regular))
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .onChange(of: manager.preferUserApplications) { _, _ in
                            manager.rescanLocalInstallations()
                        }

                        Rectangle()
                            .fill(hairlineColor)
                            .frame(height: 1)

                        HStack {
                            Text("Re-scan local /Applications and ~/Applications bundles")
                                .font(BrandFonts.body(13.5, weight: .regular))
                                .foregroundStyle(.secondary)
                            Spacer()
                            Button("Rescan Installed Apps") {
                                manager.rescanLocalInstallations()
                                manager.showNotice("Rescanned installed applications")
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                }

                settingsCard(title: "About apps.mac Launcher") {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Version 1.0.0 • MIT Open Source")
                                .font(BrandFonts.mono(12, weight: .medium))
                                .foregroundStyle(.secondary)
                            Spacer()
                            Button("Visit appsdotmac.dev") {
                                openURL(URL(string: "https://appsdotmac.dev")!)
                            }
                            .buttonStyle(.link)
                        }

                        Rectangle()
                            .fill(hairlineColor)
                            .frame(height: 1)

                        HStack(spacing: 12) {
                            typographySample(title: "Outfit", sample: "Heading Sans", font: BrandFonts.heading(16, weight: .bold))
                            typographySample(title: "Instrument Serif", sample: "Editorial Accent", font: BrandFonts.serif(19, italic: true))
                            typographySample(title: "Source Sans 3", sample: "Crisp UI Body", font: BrandFonts.body(15, weight: .medium))
                        }
                    }
                }
            }
        }
    }

    // MARK: - Pinned Bottom Status Bar

    private var bottomStatusBar: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(hairlineColor)
                .frame(height: 1)

            HStack {
                Text("\(checkedStatusLabel)  ·  USING APPS.MAC & GITHUB API")
                    .font(BrandFonts.mono(10, weight: .medium))
                    .tracking(0.8)
                    .foregroundStyle(.secondary)

                Spacer()

                HStack(spacing: 14) {
                    Button {
                        openURL(URL(string: "https://appsdotmac.dev")!)
                    } label: {
                        Image(systemName: "globe")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help("Visit appsdotmac.dev")

                    Button {
                        openURL(URL(string: "https://github.com/Charles12214")!)
                    } label: {
                        Image(systemName: "chevron.left.forwardslash.chevron.right")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help("Open GitHub Profile")

                    Button {
                        selectedTab = .settings
                    } label: {
                        Image(systemName: "gearshape")
                            .font(.system(size: 12))
                            .foregroundStyle(selectedTab == .settings ? Color(hex: "1A73E8") : .secondary)
                    }
                    .buttonStyle(.plain)
                    .help("Launcher Preferences")
                }
            }
            .padding(.horizontal, 24)
            .frame(height: 32)
            .background(colorScheme == .dark ? Color(hex: "111214") : Color(nsColor: .windowBackgroundColor))
        }
    }

    private var checkedStatusLabel: String {
        if manager.isRefreshing {
            return "CHECKING RELEASES…"
        }
        guard let checked = manager.lastCheckedAt else {
            return "READY TO CHECK RELEASES"
        }
        let elapsed = Date().timeIntervalSince(checked)
        if elapsed < 60 {
            return "CHECKED JUST NOW"
        }
        let mins = Int(elapsed / 60)
        return mins == 1 ? "CHECKED 1 MIN AGO" : "CHECKED \(mins) MINS AGO"
    }

    private func settingsCard<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(BrandFonts.mono(10.5, weight: .bold))
                .tracking(0.8)
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
            content()
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(controlSurface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(hairlineColor, lineWidth: 1)
        )
    }

    private func typographySample(title: String, sample: String, font: Font) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(sample)
                .font(font)
            Text(title)
                .font(BrandFonts.mono(10.5, weight: .regular))
                .foregroundStyle(.tertiary)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.primary.opacity(0.04))
        )
    }

    private func noticePill(_ message: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(Color(hex: "34C759"))
            Text(message)
                .font(BrandFonts.body(13, weight: .semiBold))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 9)
        .background(.ultraThinMaterial)
        .clipShape(Capsule())
        .overlay(Capsule().stroke(Color.primary.opacity(0.12), lineWidth: 1))
        .shadow(color: .black.opacity(0.18), radius: 12, y: 4)
    }
}
