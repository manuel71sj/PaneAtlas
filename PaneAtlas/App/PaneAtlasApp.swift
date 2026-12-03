import SwiftUI

@main
struct PaneAtlasApp: App {
    @State private var trusted = Permission.requestAccessibility()
    @State private var spaces = Spaces.list()

    init() {
        Displays.log()
        Hotkey.start()
    }

    var body: some Scene {
        MenuBarExtra("PaneAtlas", systemImage: "rectangle.3.group") {
            Text(trusted ? "손쉬운 사용: 허용됨" : "손쉬운 사용: 허용 안 됨")
            Button("권한 다시 확인") { trusted = Permission.requestAccessibility() }
            Button("모니터 정보 기록") { Displays.log() }
            Button("창 목록 기록") { Windows.log() }
            Button("Space 목록 기록") {
                spaces = Spaces.list()
                Spaces.log()
            }
            Menu("Space 전환") {
                ForEach(spaces) { space in
                    Button(Spaces.label(space)) { Spaces.switchTo(space) }
                }
            }
            Divider()
            Button("맨 앞 창 → 다음 모니터로") { Windows.moveFrontmost(.nextScreen) }
            Button("맨 앞 창 → 왼쪽 반") { Windows.moveFrontmost(.leftHalf) }
            Button("맨 앞 창 → 오른쪽 반") { Windows.moveFrontmost(.rightHalf) }
            Button("맨 앞 창 → 전체") { Windows.moveFrontmost(.full) }
            Divider()
            Button("종료") { NSApplication.shared.terminate(nil) }
                .keyboardShortcut("q")
        }
    }
}
