import AppKit

/// 워크스페이스 = 이름 + 레이아웃 + 실행할 앱 목록
struct Workspace: Codable, Identifiable {
    struct App: Codable, Hashable {
        let bundleID: String
        let name: String
    }

    var id: String { name }
    let name: String
    /// 저장된 레이아웃의 이름
    var layoutName: String?
    var apps: [App] = []
}

/// 워크스페이스 목록. ~/Library/Application Support/PaneAtlas/workspaces.json에 둔다
@MainActor @Observable
final class WorkspaceStore {
    static let shared = WorkspaceStore()
    private(set) var workspaces: [Workspace]

    private let url = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("PaneAtlas/workspaces.json")

    private init() {
        workspaces = (try? JSONDecoder().decode([Workspace].self, from: Data(contentsOf: url))) ?? []
    }

    func add(name: String) {
        guard !workspaces.contains(where: { $0.name == name }) else { return }
        workspaces.append(Workspace(name: name))
        write()
    }

    func delete(_ workspace: Workspace) {
        workspaces.removeAll { $0.name == workspace.name }
        write()
    }

    func update(_ workspace: Workspace) {
        guard let index = workspaces.firstIndex(where: { $0.name == workspace.name }) else { return }
        workspaces[index] = workspace
        write()
    }

    /// 꺼져 있는 앱을 실행하고, 목록의 앱마다 창이 생길 때까지 0.3초 간격 최대 5초 기다린 뒤 레이아웃을 적용한다
    func switchTo(_ workspace: Workspace) {
        for app in workspace.apps where NSRunningApplication.runningApplications(withBundleIdentifier: app.bundleID).isEmpty {
            if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: app.bundleID) {
                NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
            }
        }
        Task {
            for _ in 0..<17 {
                let withWindows = Set(Windows.list().compactMap { NSRunningApplication(processIdentifier: $0.pid)?.bundleIdentifier })
                if workspace.apps.allSatisfy({ withWindows.contains($0.bundleID) }) { break }
                try? await Task.sleep(for: .milliseconds(300))
            }
            if let layout = LayoutStore.shared.layouts.first(where: { $0.name == workspace.layoutName }) {
                await LayoutStore.shared.restore(layout)
            }
        }
    }

    private func write() {
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(workspaces).write(to: url)
    }
}
