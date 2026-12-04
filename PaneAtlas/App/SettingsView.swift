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

/// 설정 창: 일반(호출 키·모니터별 격자), 레이아웃
struct SettingsView: View {
    var body: some View {
        TabView {
            GeneralSettings().tabItem { Text("일반") }
            LayoutSettings().tabItem { Text("레이아웃") }
            RuleSettings().tabItem { Text("배치 규칙") }
            WorkspaceSettings().tabItem { Text("워크스페이스") }
        }
        .frame(width: 460)
    }
}

/// 워크스페이스 만들기·편집·삭제
private struct WorkspaceSettings: View {
    @State private var newName = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                TextField("새 워크스페이스 이름", text: $newName)
                Button("추가") {
                    let name = newName.trimmingCharacters(in: .whitespaces)
                    if !name.isEmpty { WorkspaceStore.shared.add(name: name) }
                    newName = ""
                }
            }
            ForEach(WorkspaceStore.shared.workspaces) { workspace in
                WorkspaceRow(workspace: workspace)
                Divider()
            }
            Text("메뉴 막대의 「워크스페이스」에서 고르면 꺼져 있는 앱을 켜고 레이아웃을 적용합니다.")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// 워크스페이스 하나: 레이아웃 고르기, 앱 추가·빼기, 삭제
private struct WorkspaceRow: View {
    let workspace: Workspace

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(workspace.name).bold()
                Spacer()
                Button("삭제") { WorkspaceStore.shared.delete(workspace) }
            }
            Picker("레이아웃", selection: Binding(get: { workspace.layoutName ?? "" }, set: { name in
                var updated = workspace
                updated.layoutName = name.isEmpty ? nil : name
                WorkspaceStore.shared.update(updated)
            })) {
                Text("없음").tag("")
                ForEach(LayoutStore.shared.layouts) { Text($0.name).tag($0.name) }
            }
            HStack {
                ForEach(workspace.apps, id: \.self) { app in
                    Button("\(app.name) ✕") {
                        var updated = workspace
                        updated.apps.removeAll { $0 == app }
                        WorkspaceStore.shared.update(updated)
                    }
                }
                Menu("앱 추가") {
                    ForEach(NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular }, id: \.processIdentifier) { running in
                        if let bundleID = running.bundleIdentifier {
                            Button(running.localizedName ?? bundleID) {
                                var updated = workspace
                                let app = Workspace.App(bundleID: bundleID, name: running.localizedName ?? bundleID)
                                if !updated.apps.contains(app) { updated.apps.append(app) }
                                WorkspaceStore.shared.update(updated)
                            }
                        }
                    }
                }
                .fixedSize()
            }
        }
    }
}

/// 앱별 배치 규칙 목록과 삭제
private struct RuleSettings: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if RuleStore.shared.rules.isEmpty {
                Text("정한 규칙이 없습니다. 지도에서 창 상자를 우클릭해 「이 자리를 … 규칙으로」를 고릅니다.")
                    .foregroundStyle(.secondary)
            }
            ForEach(RuleStore.shared.rules) { rule in
                HStack {
                    Text(rule.appName)
                    Text(Displays.list().first { $0.uuid == rule.displayUUID }.map { "모니터 \($0.number) · \($0.name)" } ?? "연결되지 않은 모니터")
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("삭제") { RuleStore.shared.delete(rule) }
                }
            }
            Text("규칙이 있는 앱을 실행하면 첫 창을 정한 모니터의 정한 자리에 둡니다.")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// 레이아웃 목록과 삭제
private struct LayoutSettings: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if LayoutStore.shared.layouts.isEmpty {
                Text("저장한 레이아웃이 없습니다. 메뉴 막대의 「레이아웃 저장…」으로 저장합니다.")
                    .foregroundStyle(.secondary)
            }
            Text("자동 복원: 모니터 구성이 저장할 때와 같아지면 그 레이아웃을 적용합니다.")
                .font(.callout)
                .foregroundStyle(.secondary)
            ForEach(LayoutStore.shared.layouts) { layout in
                HStack {
                    Text(layout.name)
                    Text("창 \(layout.entries.count)개").foregroundStyle(.secondary)
                    Spacer()
                    Toggle("자동 복원", isOn: Binding(get: { layout.autoRestore ?? false },
                                                   set: { LayoutStore.shared.setAutoRestore(layout, $0) }))
                        .disabled(layout.displays == nil)
                        .help(layout.displays == nil ? "모니터 구성 기록이 없는 예전 레이아웃입니다. 다시 저장하면 켤 수 있습니다." : "")
                    Button("삭제") { LayoutStore.shared.delete(layout) }
                }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// 지도를 여는 수식 키, 모니터별 격자
private struct GeneralSettings: View {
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
