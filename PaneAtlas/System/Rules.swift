import AppKit

/// 앱별 배치 규칙: 앱이 실행되면 첫 창을 정한 모니터의 정한 자리에 둔다
struct PlacementRule: Codable, Identifiable {
    var id: String { bundleID }
    let bundleID: String
    let appName: String
    let displayUUID: String
    /// 모니터 frame 왼쪽 위 기준 위치·크기
    let frame: CGRect
}

/// 배치 규칙 목록. ~/Library/Application Support/PaneAtlas/rules.json에 둔다
@MainActor @Observable
final class RuleStore {
    static let shared = RuleStore()
    private(set) var rules: [PlacementRule]

    private let url = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("PaneAtlas/rules.json")

    private init() {
        rules = (try? JSONDecoder().decode([PlacementRule].self, from: Data(contentsOf: url))) ?? []
    }

    /// 이 창의 지금 자리를 그 앱의 규칙으로 저장한다. 같은 앱 규칙은 바꾼다
    func set(from window: Windows.Window) {
        let center = CGPoint(x: window.frame.midX, y: window.frame.midY)
        guard let bundleID = NSRunningApplication(processIdentifier: window.pid)?.bundleIdentifier,
              let display = Displays.list().first(where: { $0.frame.contains(center) }) else { return }
        rules.removeAll { $0.bundleID == bundleID }
        rules.append(PlacementRule(bundleID: bundleID, appName: window.appName, displayUUID: display.uuid,
                                   frame: window.frame.offsetBy(dx: -display.frame.minX, dy: -display.frame.minY)))
        write()
    }

    func delete(_ rule: PlacementRule) {
        rules.removeAll { $0.bundleID == rule.bundleID }
        write()
    }

    /// 앱 실행을 지켜보다 규칙이 있는 앱이면 첫 창을 그 자리에 둔다
    func start() {
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didLaunchApplicationNotification,
                                                          object: nil, queue: .main) { [weak self] note in
            guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
            let bundleID = app.bundleIdentifier
            let pid = app.processIdentifier
            MainActor.assumeIsolated { self?.apply(bundleID: bundleID, pid: pid) }
        }
    }

    /// 실행 알림 시점에는 창이 아직 없어, 첫 창이 생길 때까지 0.2초 간격으로 최대 5초 기다린다
    private func apply(bundleID: String?, pid: pid_t) {
        guard let rule = rules.first(where: { $0.bundleID == bundleID }) else { return }
        Task {
            for _ in 0..<25 {
                if let window = Windows.list().first(where: { $0.pid == pid }) {
                    guard let display = Displays.list().first(where: { $0.uuid == rule.displayUUID }) else { return }
                    _ = Windows.move(window, to: rule.frame.offsetBy(dx: display.frame.minX, dy: display.frame.minY))
                    return
                }
                try? await Task.sleep(for: .milliseconds(200))
            }
        }
    }

    private func write() {
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(rules).write(to: url)
    }
}
