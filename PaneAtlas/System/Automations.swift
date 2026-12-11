import AppKit

/// 자동화 규칙 하나. 트리거가 일어나면 run의 paneatlas:// URL을 실행한다
struct Automation: Decodable {
    enum Trigger: String, Decodable {
        case appLaunch, displaysChange
    }

    let when: Trigger
    /// appLaunch: 실행된 앱의 번들 ID
    let app: String?
    /// displaysChange: 바뀐 뒤 모니터 개수. 없으면 바뀔 때마다
    let displays: Int?
    let run: URL
}

/// ~/Library/Application Support/PaneAtlas/automations.json의 규칙. 고친 내용이 바로 반영되도록 트리거마다 읽는다
@MainActor
enum Automations {
    private static let url = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("PaneAtlas/automations.json")

    private static func load() -> [Automation] {
        (try? JSONDecoder().decode([Automation].self, from: Data(contentsOf: url))) ?? []
    }

    static func start() {
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didLaunchApplicationNotification,
                                                          object: nil, queue: .main) { note in
            guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
            let bundleID = app.bundleIdentifier
            let pid = app.processIdentifier
            MainActor.assumeIsolated { appLaunched(bundleID: bundleID, pid: pid) }
        }
    }

    /// 실행 알림 시점에는 창이 아직 없어, 그 앱의 첫 창이 생길 때까지 0.2초 간격으로 최대 5초 기다린 뒤 실행한다
    private static func appLaunched(bundleID: String?, pid: pid_t) {
        let matched = load().filter { $0.when == .appLaunch && $0.app == bundleID }
        guard !matched.isEmpty else { return }
        Task {
            for _ in 0..<25 {
                if Windows.list().contains(where: { $0.pid == pid }) { break }
                try? await Task.sleep(for: .milliseconds(200))
            }
            for automation in matched {
                await URLCommand.parse(automation.run)?.runAsync()
            }
        }
    }

    /// 모니터 조합(UUID 집합)이 바뀌고 자리 잡은 뒤 LayoutStore가 부른다
    static func displaysChanged(displays: Set<String>) async {
        for automation in load() where automation.when == .displaysChange && (automation.displays ?? displays.count) == displays.count {
            guard Set(Displays.list().map(\.uuid)) == displays else { return }
            await URLCommand.parse(automation.run)?.runAsync()
        }
    }
}
