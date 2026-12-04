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
            Hotkey.start { MapPanel.shared.toggle() }
            permission.start()
            LayoutStore.shared.startAutoRestore()
            RuleStore.shared.start()
        }
    }
}
