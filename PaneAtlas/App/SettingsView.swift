import SwiftUI

/// 설정 창: 지도를 여는 수식 키
struct SettingsView: View {
    @AppStorage(Hotkey.modifierKey) private var modifier = "command"

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Picker("지도 열기", selection: $modifier) {
                Text("⌘").tag("command")
                Text("⌥").tag("option")
                Text("⌃").tag("control")
                Text("⇧").tag("shift")
            }
            .pickerStyle(.segmented)
            Text("두 번 누르기 · 마우스가 있는 모니터에 열립니다")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .padding(20)
        .frame(width: 380)
    }
}
