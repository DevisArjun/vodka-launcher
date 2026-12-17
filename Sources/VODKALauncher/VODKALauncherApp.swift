import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    weak var viewModel: LauncherViewModel?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        DispatchQueue.main.async {
            for window in NSApp.windows {
                window.titlebarAppearsTransparent = true
                window.backgroundColor = NSColor(red: 0.043, green: 0.043, blue: 0.051, alpha: 1.0)
                window.isMovableByWindowBackground = true
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        viewModel?.stopRunning()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

@main
struct VODKALauncherApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var viewModel = LauncherViewModel()

    var body: some Scene {
        WindowGroup("VODKA Launcher") {
            ContentView(vm: viewModel)
                .frame(minWidth: 1060, minHeight: 680)
                .onAppear {
                    appDelegate.viewModel = viewModel
                }
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1260, height: 820)
    }
}
