import SwiftUI

@main
struct PaneAtlasApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate

    var body: some Scene {
        MenuBarExtra("PaneAtlas", systemImage: "rectangle.3.group") {
            MenuBar(permission: delegate.permission)
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    @MainActor let permission = Permission()

    func applicationDidFinishLaunching(_ notification: Notification) {
        MainActor.assumeIsolated {
            // 전역 이벤트 모니터를 App.init(실행 완료 전)에서 등록하면 앱이 마우스·키 이벤트를 전혀 받지 못한다
            Hotkey.start()
            permission.start()
        }
    }
}
