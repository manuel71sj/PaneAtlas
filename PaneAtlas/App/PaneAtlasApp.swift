import SwiftUI

@main
struct PaneAtlasApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate

    var body: some Scene {
        MenuBarExtra("PaneAtlas", systemImage: "rectangle.3.group") {
            MenuBar(permission: delegate.permission)
        }
        Settings {
            SettingsView()
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    @MainActor let permission = Permission()

    func applicationDidFinishLaunching(_ notification: Notification) {
        MainActor.assumeIsolated {
            Hotkey.start(onDoubleTap: { MapPanel.shared.toggle() },
                         onTile: { if let display = Tiling.mouseDisplay() { Tiling.tile(display) } })
            permission.start()
            LayoutStore.shared.startAutoRestore()
            RuleStore.shared.start()
            Automations.start()
        }
    }

    /// paneatlas:// URL로 부른 명령
    func application(_ application: NSApplication, open urls: [URL]) {
        MainActor.assumeIsolated {
            for url in urls {
                URLCommand.parse(url)?.run()
            }
        }
    }
}
