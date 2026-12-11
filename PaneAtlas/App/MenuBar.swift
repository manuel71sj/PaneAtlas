import SwiftUI

/// 메뉴 막대 메뉴: 권한 상태, 레이아웃, 설정, 종료
struct MenuBar: View {
    let permission: Permission
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        Text(permission.accessibility ? "손쉬운 사용 권한: 허용됨" : "손쉬운 사용 권한: 허용 안 됨")
        Text(permission.desktopShortcuts ? "데스크탑 전환 단축키: 켜짐" : "데스크탑 전환 단축키: 꺼짐")
        Divider()
        Button("레이아웃 저장…") {
            if let name = askLayoutName() {
                Task { await LayoutStore.shared.save(name: name) }
            }
        }
        Menu("레이아웃 복원") {
            ForEach(LayoutStore.shared.layouts) { layout in
                Button(layout.name) {
                    Task { await LayoutStore.shared.restore(layout) }
                }
            }
        }
        .disabled(LayoutStore.shared.layouts.isEmpty)
        Menu("워크스페이스") {
            ForEach(WorkspaceStore.shared.workspaces) { workspace in
                Button(workspace.name) { WorkspaceStore.shared.switchTo(workspace) }
            }
        }
        .disabled(WorkspaceStore.shared.workspaces.isEmpty)
        Divider()
        Button("설정…") {
            NSApp.activate()
            openSettings()
        }
        .keyboardShortcut(",")
        Divider()
        Button("종료") { NSApplication.shared.terminate(nil) }
            .keyboardShortcut("q")
    }

    /// 레이아웃 이름을 묻는다. 취소하거나 비워 두면 nil
    private func askLayoutName() -> String? {
        let alert = NSAlert()
        alert.messageText = "레이아웃 저장"
        alert.informativeText = "모든 데스크탑의 창 배치를 이 이름으로 저장합니다. 같은 이름이 있으면 바꿉니다."
        let field = NSTextField(frame: CGRect(x: 0, y: 0, width: 260, height: 24))
        alert.accessoryView = field
        alert.addButton(withTitle: "저장")
        alert.addButton(withTitle: "취소")
        alert.window.initialFirstResponder = field
        NSApp.activate()
        guard alert.runModal() == .alertFirstButtonReturn else { return nil }
        let name = field.stringValue.trimmingCharacters(in: .whitespaces)
        return name.isEmpty ? nil : name
    }
}
