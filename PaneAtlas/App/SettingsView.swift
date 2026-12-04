import SwiftUI

/// 모니터별 격자(가로 칸 × 세로 칸). 모니터 UUID마다 UserDefaults에 둔다. 1×1은 격자 없음
enum Grid {
    static func columnsKey(_ uuid: String) -> String { "grid.\(uuid).columns" }
    static func rowsKey(_ uuid: String) -> String { "grid.\(uuid).rows" }

    static func of(_ uuid: String) -> (columns: Int, rows: Int) {
        let defaults = UserDefaults.standard
        return (max(defaults.integer(forKey: columnsKey(uuid)), 1), max(defaults.integer(forKey: rowsKey(uuid)), 1))
    }
}

/// 설정 창: 지도를 여는 수식 키, 모니터별 격자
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
            Divider().padding(.vertical, 8)
            Text("모니터별 격자").bold()
            ForEach(Displays.list(), id: \.uuid) { display in
                GridRow(display: display)
            }
            Text("1×1은 격자 없음 · 격자가 있으면 가장자리 띠 안쪽에 놓을 때 마우스 아래 칸에 맞춥니다")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .padding(20)
        .frame(width: 420)
    }
}

/// 모니터 하나의 격자 설정
private struct GridRow: View {
    let display: Displays.Display
    @AppStorage private var columns: Int
    @AppStorage private var rows: Int

    init(display: Displays.Display) {
        self.display = display
        _columns = AppStorage(wrappedValue: 1, Grid.columnsKey(display.uuid))
        _rows = AppStorage(wrappedValue: 1, Grid.rowsKey(display.uuid))
    }

    var body: some View {
        HStack {
            Text("모니터 \(display.number) · \(display.name)")
            Spacer()
            Stepper("가로 \(columns)", value: $columns, in: 1...6)
            Text("×")
            Stepper("세로 \(rows)", value: $rows, in: 1...6)
        }
    }
}
