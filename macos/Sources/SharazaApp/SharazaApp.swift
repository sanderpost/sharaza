import AppKit
import SharazaKit
import Sparkle
import SwiftUI

@MainActor
enum SharazaRuntime {
    static var appState: AppState?
}

@MainActor
final class SharazaAppDelegate: NSObject, NSApplicationDelegate {
    func applicationWillFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        SharazaUpdater.shared.start()
        SharazaRuntime.appState?.handleCLIArguments(CommandLine.arguments)
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls {
            SharazaRuntime.appState?.handleOpenedFileURL(url)
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        // Keep running in macOS Menu Bar when workspace window is closed, matching ShareX tray lifecycle
        false
    }

    func applicationWillTerminate(_ notification: Notification) {
        GlobalHotkeyManager.shared.unregisterAll()
    }
}

@main
struct SharazaApp: App {
    @NSApplicationDelegateAdaptor(SharazaAppDelegate.self) private var appDelegate
    @StateObject private var appState: AppState = {
        do {
            let state = try AppState()
            SharazaRuntime.appState = state
            return state
        } catch {
            fatalError("Failed to initialize Sharaza Core: \(error.localizedDescription)")
        }
    }()

    var body: some Scene {
        MenuBarExtra("Sharaza", systemImage: "camera.aperture") {
            MenuBarContentView(appState: appState) {
                SharazaUpdater.shared.checkForUpdates()
            }
        }
    }
}

/// Sparkle updater for the menu-bar app. The feed is the appcast attached to the latest GitHub release.
final class SharazaUpdater: NSObject, SPUStandardUserDriverDelegate {
    static let shared = SharazaUpdater()

    private var controller: SPUStandardUpdaterController?

    func start() {
        guard controller == nil else { return }
        controller = SPUStandardUpdaterController(
            startingUpdater: true,
            updaterDelegate: nil,
            userDriverDelegate: self
        )
    }

    func checkForUpdates() {
        start()
        NSApp.activate(ignoringOtherApps: true)
        controller?.checkForUpdates(nil)
    }

    func standardUserDriverWillHandleShowingUpdate(
        _ handleShowingUpdate: Bool,
        forUpdate update: SUAppcastItem,
        state: SPUUserUpdateState
    ) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func standardUserDriverWillFinishUpdateSession() {
        NSApp.setActivationPolicy(.accessory)
    }
}
