import Foundation
import AppKit
import SwiftUI

@MainActor
public final class AppInstallManager: ObservableObject {
    public static let shared = AppInstallManager()

    @Published public var apps: [ManagedApp] = ManagedApp.catalog
    @Published public var statuses: [String: AppRuntimeStatus] = [:]
    @Published public var isRefreshing: Bool = false
    @Published public var lastCheckedAt: Date? = nil
    @Published public var globalNotice: String? = nil

    @AppStorage("appsdotmac_install_in_user_apps") public var preferUserApplications: Bool = false

    private var activeTasks: [String: URLSessionDownloadTask] = [:]
    private var noticeDismissTask: Task<Void, Never>? = nil

    public init() {
        for app in apps {
            statuses[app.id] = AppRuntimeStatus()
        }
        rescanLocalInstallations()
    }

    public var countInstalled: Int {
        apps.filter { status(for: $0).isInstalled }.count
    }

    public var countUpdatesAvailable: Int {
        apps.filter { status(for: $0).hasUpdate }.count
    }

    public var appsWithUpdates: [ManagedApp] {
        apps.filter { status(for: $0).hasUpdate }
    }

    public func status(for app: ManagedApp) -> AppRuntimeStatus {
        statuses[app.id] ?? AppRuntimeStatus()
    }

    public func rescanLocalInstallations() {
        for app in apps {
            var current = statuses[app.id] ?? AppRuntimeStatus()
            if let found = detectLocalInstallation(for: app) {
                current.installedURL = found.url
                current.installedVersion = found.version
            } else {
                current.installedURL = nil
                current.installedVersion = nil
            }
            statuses[app.id] = current
        }
    }

    public func refreshAll() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }

        rescanLocalInstallations()

        await withTaskGroup(of: (String, GitHubRelease?).self) { group in
            for app in apps {
                group.addTask {
                    let release = try? await Self.fetchLatestRelease(for: app)
                    return (app.id, release)
                }
            }

            for await (appId, release) in group {
                if let release {
                    var st = statuses[appId] ?? AppRuntimeStatus()
                    st.latestRelease = release
                    statuses[appId] = st
                }
            }
        }

        lastCheckedAt = Date()
    }

    public func updateAll() async {
        let targets = appsWithUpdates
        for app in targets {
            if !status(for: app).isBusy {
                await installOrUpdate(app)
            }
        }
    }

    public func installOrUpdate(_ app: ManagedApp) async {
        guard !status(for: app).isBusy else { return }

        setPhase(.downloading(progress: 0, bytesWritten: 0, totalBytes: 0), for: app.id)

        do {
            let release: GitHubRelease
            if let existing = status(for: app).latestRelease, existing.assets.contains(where: { $0.name.lowercased().hasSuffix(".dmg") }) {
                release = existing
            } else {
                let fetched = try await Self.fetchLatestRelease(for: app)
                var st = statuses[app.id] ?? AppRuntimeStatus()
                st.latestRelease = fetched
                statuses[app.id] = st
                release = fetched
            }

            guard let asset = release.assets.first(where: { $0.name.lowercased().hasSuffix(".dmg") }) else {
                throw LauncherError.missingDmgAsset(app.name)
            }

            let tempDmg = FileManager.default.temporaryDirectory
                .appendingPathComponent("appsdotmac-\(app.id)-\(UUID().uuidString).dmg")

            let downloadedURL = try await downloadFile(
                from: asset.browserDownloadUrl,
                to: tempDmg,
                appId: app.id,
                expectedBytes: asset.size
            )

            setPhase(.mounting, for: app.id)

            let preferUser = preferUserApplications
            let existingInstalled = status(for: app).installedURL
            let appId = app.id
            let bundleId = app.bundleIdentifier
            let bundleName = app.appBundleName

            let installedDestination = try await Task.detached(priority: .userInitiated) {
                try Self.installFromDmg(
                    dmgURL: downloadedURL,
                    appBundleName: bundleName,
                    bundleIdentifier: bundleId,
                    existingInstalledURL: existingInstalled,
                    preferUserApplications: preferUser,
                    onStageChange: { stage in
                        Task { @MainActor in
                            AppInstallManager.shared.setPhase(stage, for: appId)
                        }
                    }
                )
            }.value

            activeTasks.removeValue(forKey: app.id)
            rescanLocalInstallations()

            var st = statuses[app.id] ?? AppRuntimeStatus()
            st.installedURL = installedDestination
            st.installedVersion = Self.readBundleShortVersion(at: installedDestination) ?? VersionComparator.normalized(release.tagName)
            st.phase = .idle
            statuses[app.id] = st

            showNotice("\(app.name) v\(VersionComparator.normalized(release.tagName)) installed")
        } catch is CancellationError {
            activeTasks.removeValue(forKey: app.id)
            setPhase(.idle, for: app.id)
        } catch let nsError as NSError where nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled {
            activeTasks.removeValue(forKey: app.id)
            setPhase(.idle, for: app.id)
        } catch {
            activeTasks.removeValue(forKey: app.id)
            setPhase(.failed(message: error.localizedDescription), for: app.id)
        }
    }

    public func cancelInstall(for app: ManagedApp) {
        if let task = activeTasks[app.id] {
            task.cancel()
            activeTasks.removeValue(forKey: app.id)
        }
        setPhase(.idle, for: app.id)
    }

    public func openApp(_ app: ManagedApp) {
        guard let url = status(for: app).installedURL else { return }
        let config = NSWorkspace.OpenConfiguration()
        config.activates = true
        NSWorkspace.shared.openApplication(at: url, configuration: config) { [weak self] _, error in
            if let error {
                Task { @MainActor in
                    self?.showNotice("Could not open \(app.name): \(error.localizedDescription)")
                }
            }
        }
    }

    public func revealInFinder(_ app: ManagedApp) {
        guard let url = status(for: app).installedURL else { return }
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    public func uninstallApp(_ app: ManagedApp) {
        guard let url = status(for: app).installedURL else { return }

        let running = NSRunningApplication.runningApplications(withBundleIdentifier: app.bundleIdentifier)
        for proc in running {
            proc.terminate()
        }

        do {
            try FileManager.default.trashItem(at: url, resultingItemURL: nil)
            rescanLocalInstallations()
            setPhase(.idle, for: app.id)
            showNotice("Moved \(app.name) to Trash")
        } catch {
            setPhase(.failed(message: "Could not move \(app.name) to Trash: \(error.localizedDescription)"), for: app.id)
        }
    }

    public func showNotice(_ message: String) {
        globalNotice = message
        noticeDismissTask?.cancel()
        noticeDismissTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled else { return }
            self?.globalNotice = nil
        }
    }

    private func setPhase(_ phase: InstallPhase, for appId: String) {
        var st = statuses[appId] ?? AppRuntimeStatus()
        st.phase = phase
        statuses[appId] = st
    }

    // MARK: - Local Installation Detection

    private func detectLocalInstallation(for app: ManagedApp) -> (url: URL, version: String?)? {
        let fm = FileManager.default
        let sysURL = URL(fileURLWithPath: "/Applications/\(app.appBundleName)")
        let userURL = fm.homeDirectoryForCurrentUser.appendingPathComponent("Applications/\(app.appBundleName)")

        let preferredCandidates = preferUserApplications ? [userURL, sysURL] : [sysURL, userURL]
        for candidate in preferredCandidates where fm.fileExists(atPath: candidate.path) {
            return (candidate, Self.readBundleShortVersion(at: candidate))
        }

        if let lsURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: app.bundleIdentifier) {
            let path = lsURL.path
            let isExcluded = path.contains("/.Trash/")
                || path.hasPrefix("/Volumes/")
                || path.contains("/DerivedData/")
                || path.contains("/.build/")
                || path.hasPrefix("/private/tmp/")
                || path.hasPrefix("/tmp/")
            if !isExcluded && fm.fileExists(atPath: path) {
                return (lsURL, Self.readBundleShortVersion(at: lsURL))
            }
        }
        return nil
    }

    private nonisolated static func readBundleShortVersion(at appURL: URL) -> String? {
        let plistURL = appURL.appendingPathComponent("Contents/Info.plist")
        guard let data = try? Data(contentsOf: plistURL),
              let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any] else {
            return nil
        }
        let raw = (plist["CFBundleShortVersionString"] as? String)
            ?? (plist["CFBundleVersion"] as? String)
        return raw.map { VersionComparator.normalized($0) }
    }

    // MARK: - GitHub API

    private nonisolated static func fetchLatestRelease(for app: ManagedApp) async throws -> GitHubRelease {
        var request = URLRequest(url: app.latestReleaseAPIURL)
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.timeoutInterval = 15
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("2022-11-28", forHTTPHeaderField: "X-GitHub-Api-Version")
        request.setValue("appsdotmac-launcher/1.0", forHTTPHeaderField: "User-Agent")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            let code = (response as? HTTPURLResponse)?.statusCode ?? -1
            throw LauncherError.networkError("GitHub API returned HTTP \(code)")
        }

        return try JSONDecoder().decode(GitHubRelease.self, from: data)
    }

    // MARK: - Streaming Download

    private func downloadFile(from remoteURL: URL, to localURL: URL, appId: String, expectedBytes: Int64) async throws -> URL {
        try? FileManager.default.removeItem(at: localURL)

        return try await withCheckedThrowingContinuation { continuation in
            let delegate = DownloadDelegate(
                destinationURL: localURL,
                expectedBytes: expectedBytes,
                onProgress: { [weak self] written, total in
                    let denom = total > 0 ? total : expectedBytes
                    let frac = denom > 0 ? min(1.0, max(0.0, Double(written) / Double(denom))) : 0.0
                    Task { @MainActor in
                        guard let self else { return }
                        if case .downloading = self.status(forId: appId).phase {
                            self.setPhase(.downloading(progress: frac, bytesWritten: written, totalBytes: denom), for: appId)
                        }
                    }
                },
                onComplete: { result in
                    continuation.resume(with: result)
                }
            )

            let config = URLSessionConfiguration.ephemeral
            config.timeoutIntervalForRequest = 30
            config.timeoutIntervalForResource = 600
            let session = URLSession(configuration: config, delegate: delegate, delegateQueue: nil)
            let task = session.downloadTask(with: remoteURL)
            self.activeTasks[appId] = task
            task.resume()
            session.finishTasksAndInvalidate()
        }
    }

    private func status(forId id: String) -> AppRuntimeStatus {
        statuses[id] ?? AppRuntimeStatus()
    }

    // MARK: - Native DMG Mount & Install

    private nonisolated static func installFromDmg(
        dmgURL: URL,
        appBundleName: String,
        bundleIdentifier: String,
        existingInstalledURL: URL?,
        preferUserApplications: Bool,
        onStageChange: @Sendable (InstallPhase) -> Void
    ) throws -> URL {
        let fm = FileManager.default
        defer { try? fm.removeItem(at: dmgURL) }

        let attachOut = try runProcess(
            executable: "/usr/bin/hdiutil",
            arguments: ["attach", dmgURL.path, "-nobrowse", "-noverify", "-readonly", "-plist"]
        )

        guard let plist = try PropertyListSerialization.propertyList(from: attachOut, options: [], format: nil) as? [String: Any],
              let entities = plist["system-entities"] as? [[String: Any]],
              let mountPath = entities.compactMap({ $0["mount-point"] as? String }).first else {
            throw LauncherError.installFailed("Could not locate mounted volume for disk image.")
        }

        defer {
            _ = try? runProcess(
                executable: "/usr/bin/hdiutil",
                arguments: ["detach", mountPath, "-force"]
            )
        }

        let mountURL = URL(fileURLWithPath: mountPath)
        let contents = try fm.contentsOfDirectory(at: mountURL, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])
        let sourceAppURL = contents.first(where: { $0.lastPathComponent.caseInsensitiveCompare(appBundleName) == .orderedSame })
            ?? contents.first(where: { $0.pathExtension.lowercased() == "app" })

        guard let sourceAppURL else {
            throw LauncherError.installFailed("No .app bundle found inside disk image.")
        }

        onStageChange(.installing)

        // Terminate running instances of the target app cleanly before replacement
        let running = NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier)
        if !running.isEmpty {
            for proc in running {
                proc.terminate()
            }
            let deadline = Date().addingTimeInterval(2.5)
            while Date() < deadline && running.contains(where: { !$0.isTerminated }) {
                Thread.sleep(forTimeInterval: 0.1)
            }
        }

        let targetDir = chooseInstallDirectory(
            existingInstalledURL: existingInstalledURL,
            preferUserApplications: preferUserApplications
        )
        if !fm.fileExists(atPath: targetDir.path) {
            try fm.createDirectory(at: targetDir, withIntermediateDirectories: true)
        }

        let destinationURL = targetDir.appendingPathComponent(sourceAppURL.lastPathComponent)
        let stagingDir = targetDir.appendingPathComponent(".appsdotmac-staging-\(UUID().uuidString)")
        try fm.createDirectory(at: stagingDir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: stagingDir) }

        let stagedAppURL = stagingDir.appendingPathComponent(sourceAppURL.lastPathComponent)
        _ = try runProcess(executable: "/usr/bin/ditto", arguments: [sourceAppURL.path, stagedAppURL.path])

        // Strip quarantine xattr cleanly on downloaded app copy so first launch doesn't stall
        _ = try? runProcess(executable: "/usr/bin/xattr", arguments: ["-dr", "com.apple.quarantine", stagedAppURL.path])

        if fm.fileExists(atPath: destinationURL.path) {
            if let replaced = try? fm.replaceItemAt(destinationURL, withItemAt: stagedAppURL) {
                return replaced
            }
            let backupURL = stagingDir.appendingPathComponent("backup-\(sourceAppURL.lastPathComponent)")
            try fm.moveItem(at: destinationURL, to: backupURL)
            do {
                try fm.moveItem(at: stagedAppURL, to: destinationURL)
            } catch {
                try? fm.moveItem(at: backupURL, to: destinationURL)
                throw error
            }
        } else {
            try fm.moveItem(at: stagedAppURL, to: destinationURL)
        }

        return destinationURL
    }

    private nonisolated static func chooseInstallDirectory(
        existingInstalledURL: URL?,
        preferUserApplications: Bool
    ) -> URL {
        let fm = FileManager.default
        let systemApps = URL(fileURLWithPath: "/Applications", isDirectory: true)
        let userApps = fm.homeDirectoryForCurrentUser.appendingPathComponent("Applications", isDirectory: true)

        if let existing = existingInstalledURL {
            let parent = existing.deletingLastPathComponent()
            if (parent.path == "/Applications" || parent.path == userApps.path),
               fm.isWritableFile(atPath: parent.path) {
                return parent
            }
        }

        if !preferUserApplications && fm.isWritableFile(atPath: systemApps.path) {
            return systemApps
        }
        return userApps
    }

    private nonisolated static func runProcess(executable: String, arguments: [String]) throws -> Data {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments

        let stdoutPipe = Pipe()
        let stderrPipe = Pipe()
        process.standardOutput = stdoutPipe
        process.standardError = stderrPipe

        try process.run()
        let outData = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
        let errData = stderrPipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()

        if process.terminationStatus != 0 {
            let errStr = String(data: errData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            throw LauncherError.installFailed(errStr.isEmpty ? "\(executable) exited with status \(process.terminationStatus)" : errStr)
        }
        return outData
    }
}

public enum LauncherError: LocalizedError {
    case networkError(String)
    case missingDmgAsset(String)
    case installFailed(String)

    public var errorDescription: String? {
        switch self {
        case .networkError(let msg): return msg
        case .missingDmgAsset(let app): return "No .dmg installer asset was found in the latest release for \(app)."
        case .installFailed(let msg): return msg
        }
    }
}

private final class DownloadDelegate: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
    private let destinationURL: URL
    private let expectedBytes: Int64
    private let onProgress: @Sendable (Int64, Int64) -> Void
    private let onComplete: @Sendable (Result<URL, Error>) -> Void
    private let lock = NSLock()
    private var finished = false

    init(
        destinationURL: URL,
        expectedBytes: Int64,
        onProgress: @escaping @Sendable (Int64, Int64) -> Void,
        onComplete: @escaping @Sendable (Result<URL, Error>) -> Void
    ) {
        self.destinationURL = destinationURL
        self.expectedBytes = expectedBytes
        self.onProgress = onProgress
        self.onComplete = onComplete
    }

    private func completeOnce(_ result: Result<URL, Error>) {
        lock.lock()
        let shouldSend = !finished
        finished = true
        lock.unlock()
        if shouldSend {
            onComplete(result)
        }
    }

    func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didWriteData bytesWritten: Int64,
        totalBytesWritten: Int64,
        totalBytesExpectedToWrite: Int64
    ) {
        let total = totalBytesExpectedToWrite > 0 ? totalBytesExpectedToWrite : expectedBytes
        onProgress(totalBytesWritten, total)
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        if let http = downloadTask.response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            completeOnce(.failure(LauncherError.networkError("Download failed with HTTP \(http.statusCode)")))
            return
        }

        do {
            try? FileManager.default.removeItem(at: destinationURL)
            try FileManager.default.moveItem(at: location, to: destinationURL)
            completeOnce(.success(destinationURL))
        } catch {
            completeOnce(.failure(error))
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        if let error {
            completeOnce(.failure(error))
        } else {
            completeOnce(.failure(LauncherError.networkError("Download finished unexpectedly without file output.")))
        }
    }
}
