import Foundation

/// paneatlas:// URL로 부르는 명령
enum URLCommand: Equatable {
    /// paneatlas://open
    case openMap
    /// paneatlas://layout/apply?name=…
    case applyLayout(String)
    /// paneatlas://workspace/switch?name=…
    case switchWorkspace(String)
    /// paneatlas://tile?display=current — 마우스가 있는 모니터의 창을 격자로 정리
    case tile

    /// URL을 명령으로 바꾼다. 모르는 명령이거나 이름이 없으면 nil
    static func parse(_ url: URL) -> URLCommand? {
        guard url.scheme == "paneatlas", let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        let path = [url.host ?? ""] + url.pathComponents.filter { $0 != "/" }
        let name = components.queryItems?.first { $0.name == "name" }?.value ?? ""
        switch path {
        case ["open"]:
            return .openMap
        case ["layout", "apply"] where !name.isEmpty:
            return .applyLayout(name)
        case ["workspace", "switch"] where !name.isEmpty:
            return .switchWorkspace(name)
        case ["tile"]:
            return .tile
        default:
            return nil
        }
    }

    @MainActor
    func run() {
        Task { await runAsync() }
    }

    @MainActor
    func runAsync() async {
        switch self {
        case .openMap:
            MapPanel.shared.show()
        case .applyLayout(let name):
            if let layout = LayoutStore.shared.layouts.first(where: { $0.name == name }) {
                await LayoutStore.shared.restore(layout)
            }
        case .switchWorkspace(let name):
            if let workspace = WorkspaceStore.shared.workspaces.first(where: { $0.name == name }) {
                WorkspaceStore.shared.switchTo(workspace)
            }
        case .tile:
            if let display = Tiling.mouseDisplay() {
                Tiling.tile(display)
            }
        }
    }
}
