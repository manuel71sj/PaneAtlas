import SwiftUI

/// 메뉴 막대 메뉴: 권한 상태와 종료
struct MenuBar: View {
    let permission: Permission

    var body: some View {
        Text(permission.accessibility ? "손쉬운 사용 권한: 허용됨" : "손쉬운 사용 권한: 허용 안 됨")
        Text(permission.desktopShortcuts ? "데스크탑 전환 단축키: 켜짐" : "데스크탑 전환 단축키: 꺼짐")
        Divider()
        Button("종료") { NSApplication.shared.terminate(nil) }
            .keyboardShortcut("q")
    }
}
