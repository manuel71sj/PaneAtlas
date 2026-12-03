import SwiftUI

@main
struct PaneAtlasApp: App {
    @State private var trusted = Permission.requestAccessibility()

    init() {
        Displays.log()
    }

    var body: some Scene {
        MenuBarExtra("PaneAtlas", systemImage: "rectangle.3.group") {
            Text(trusted ? "손쉬운 사용: 허용됨" : "손쉬운 사용: 허용 안 됨")
            Button("권한 다시 확인") { trusted = Permission.requestAccessibility() }
            Button("모니터 정보 기록") { Displays.log() }
            Divider()
            Button("종료") { NSApplication.shared.terminate(nil) }
                .keyboardShortcut("q")
        }
    }
}
