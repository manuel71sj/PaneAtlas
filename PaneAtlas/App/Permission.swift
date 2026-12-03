import AppKit
import ApplicationServices
import SwiftUI

/// 손쉬운 사용 권한과 「데스크탑 n으로 전환」 단축키 상태. 시스템 설정에서 바뀌는 것을 따라가려고 2초마다 다시 읽는다.
@MainActor @Observable
final class Permission {
    private(set) var accessibility = false
    private(set) var desktopShortcuts = false
    var allGranted: Bool { accessibility && desktopShortcuts }

    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var window: NSWindow?

    /// 상태를 읽고 2초마다 다시 읽기 시작한다. 안내 창을 띄우므로 앱이 실행을 마친 뒤 부른다.
    func start() {
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
        showGuideIfNeeded()
    }

    /// 꺼진 항목이 있으면 안내 창을 띄운다.
    private func showGuideIfNeeded() {
        guard !allGranted else { return }
        let window = NSWindow(contentViewController: NSHostingController(rootView: PermissionView(permission: self)))
        window.title = "PaneAtlas 권한"
        window.styleMask = [.titled, .closable]
        window.level = .floating
        window.isReleasedWhenClosed = false
        window.center()
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
        self.window = window
    }

    private func refresh() {
        accessibility = AXIsProcessTrusted()
        desktopShortcuts = Self.desktopShortcutsEnabled()
        if allGranted { window?.close() }
    }

    /// 데스크탑 수만큼의 「데스크탑 n으로 전환」(심볼릭 핫키 118번부터)이 모두 켜져 있는지
    private static func desktopShortcutsEnabled() -> Bool {
        let domain = "com.apple.symbolichotkeys" as CFString
        CFPreferencesAppSynchronize(domain)
        let hotkeys = CFPreferencesCopyAppValue("AppleSymbolicHotKeys" as CFString, domain) as? [String: Any] ?? [:]
        let desktops = Spaces.list().filter { !$0.isFullScreen }.count
        return (0..<desktops).allSatisfy { n in
            (hotkeys[String(118 + n)] as? [String: Any])?["enabled"] as? Bool == true
        }
    }
}

/// 권한이나 단축키가 꺼져 있을 때 뜨는 안내 창의 내용. 켜진 항목은 사라진다.
struct PermissionView: View {
    let permission: Permission

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            if !permission.accessibility {
                row(icon: "hand.raised",
                    message: "PaneAtlas가 다른 앱의 창을 읽고 옮기려면 손쉬운 사용 권한이 필요합니다.",
                    hint: "시스템 설정 › 개인정보 보호 및 보안 › 기기 제어 및 데이터 접근에서 PaneAtlas를 켜 주세요.",
                    url: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")
            }
            if !permission.desktopShortcuts {
                row(icon: "keyboard",
                    message: "데스크탑 타일로 Space를 전환하려면 「데스크탑 n으로 전환」 단축키가 필요합니다.",
                    hint: "시스템 설정 › 키보드 › 키보드 단축키 › Mission Control에서 「데스크탑 1로 전환」부터 데스크탑 수만큼 켜 주세요.",
                    url: "x-apple.systempreferences:com.apple.Keyboard-Settings.extension")
            }
        }
        .padding(24)
    }

    private func row(icon: String, message: String, hint: String, url: String) -> some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: icon)
                .font(.system(size: 28))
                .frame(width: 40)
            VStack(alignment: .leading, spacing: 8) {
                Text(message).bold()
                    .fixedSize(horizontal: false, vertical: true)
                Text(hint).foregroundStyle(.secondary).font(.callout)
                    .fixedSize(horizontal: false, vertical: true)
                Button("시스템 설정 열기") { NSWorkspace.shared.open(URL(string: url)!) }
                    .buttonStyle(.borderedProminent)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .frame(width: 356, alignment: .leading)
        }
    }
}
