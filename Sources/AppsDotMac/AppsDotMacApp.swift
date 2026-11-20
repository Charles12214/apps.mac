import SwiftUI
import AppKit

@MainActor
public final class AppsDotMacAppDelegate: NSObject, NSApplicationDelegate {
    public func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    public func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}

@main
public struct AppsDotMacApp: App {
    @NSApplicationDelegateAdaptor(AppsDotMacAppDelegate.self) private var appDelegate

    public init() {
        BrandFonts.registerBundledFonts()
    }

    public var body: some Scene {
        WindowGroup("apps.mac") {
            ContentView()
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 980, height: 680)
        .commands {
            CommandGroup(after: .appInfo) {
                Button("Check for Updates…") {
                    Task {
                        await AppInstallManager.shared.refreshAll()
                    }
                }
                .keyboardShortcut("r", modifiers: .command)
            }
        }
    }
}
