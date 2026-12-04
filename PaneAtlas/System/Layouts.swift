import AppKit

/// 저장된 레이아웃. 창 위치는 그 모니터의 왼쪽 위 기준이라 모니터 배치가 바뀌어도 같은 모니터의 같은 자리로 복원된다.
struct Layout: Codable, Identifiable {
    struct Entry: Codable {
        let bundleID: String
        let title: String
        let displayUUID: String
        /// 모니터 frame 왼쪽 위 기준 위치·크기
        let frame: CGRect
    }

    var id: String { name }
    let name: String
    let entries: [Entry]
    /// 저장할 때의 모니터 구성(UUID). 이 기록이 없는 예전 레이아웃은 자동 복원 대상이 아니다
    var displays: [String]? = nil
    /// 모니터 구성이 이 레이아웃과 같아지면 자동으로 복원
    var autoRestore: Bool? = nil
}

/// 매칭에 쓰는 현재 창 요약
struct LayoutCandidate {
    let id: CGWindowID
    let bundleID: String
    let title: String
}

enum LayoutMatcher {
    /// 레이아웃 항목과 현재 창을 짝짓는다. ① bundle ID와 제목이 같은 창 먼저 ② 남은 창은 같은 앱 안에서 순서대로
    /// ③ 지금 없는 모니터의 항목은 건너뛴다. (항목 번호, 창 id)를 돌려준다
    static func match(_ entries: [Layout.Entry], to windows: [LayoutCandidate], displays: Set<String>) -> [(entry: Int, window: CGWindowID)] {
        var used = Set<CGWindowID>()
        var result: [(entry: Int, window: CGWindowID)] = []
        var pending: [Int] = []
        for index in entries.indices where displays.contains(entries[index].displayUUID) {
            let entry = entries[index]
            if let window = windows.first(where: { !used.contains($0.id) && $0.bundleID == entry.bundleID && $0.title == entry.title }) {
                used.insert(window.id)
                result.append((index, window.id))
            } else {
                pending.append(index)
            }
        }
        for index in pending {
            if let window = windows.first(where: { !used.contains($0.id) && $0.bundleID == entries[index].bundleID }) {
                used.insert(window.id)
                result.append((index, window.id))
            }
        }
        return result
    }
}

/// 레이아웃 목록. ~/Library/Application Support/PaneAtlas/layouts.json에 둔다
@MainActor @Observable
final class LayoutStore {
    static let shared = LayoutStore()
    private(set) var layouts: [Layout]
    @ObservationIgnored private var pending: Task<Void, Never>?
    /// 직전 모니터 구성. 해상도·배율만 바뀐 알림에는 복원하지 않으려고 둔다
    @ObservationIgnored private var lastDisplays = Set<String>()

    private let url = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("PaneAtlas/layouts.json")

    private init() {
        layouts = (try? JSONDecoder().decode([Layout].self, from: Data(contentsOf: url))) ?? []
    }

    /// 현재 Space의 창을 이 이름으로 저장한다. 같은 이름이 있으면 바꾼다
    func save(name: String) {
        let displays = Displays.list()
        let entries = Windows.list().compactMap { window -> Layout.Entry? in
            let center = CGPoint(x: window.frame.midX, y: window.frame.midY)
            guard let bundleID = NSRunningApplication(processIdentifier: window.pid)?.bundleIdentifier,
                  let display = displays.first(where: { $0.frame.contains(center) }) else { return nil }
            return Layout.Entry(bundleID: bundleID, title: window.title, displayUUID: display.uuid,
                                frame: window.frame.offsetBy(dx: -display.frame.minX, dy: -display.frame.minY))
        }
        let autoRestore = layouts.first { $0.name == name }?.autoRestore
        layouts.removeAll { $0.name == name }
        layouts.append(Layout(name: name, entries: entries, displays: displays.map(\.uuid), autoRestore: autoRestore))
        write()
    }

    func setAutoRestore(_ layout: Layout, _ on: Bool) {
        guard let index = layouts.firstIndex(where: { $0.name == layout.name }) else { return }
        layouts[index].autoRestore = on
        write()
    }

    /// 모니터 구성(UUID 집합)이 바뀌면 같은 구성이고 자동 복원이 켜진 레이아웃을 복원한다.
    /// 재연결 직후에는 알림이 여러 번 오고 macOS가 창을 스스로 옮기므로 마지막 알림 2초 뒤에 한 번만 적용한다
    func startAutoRestore() {
        lastDisplays = Set(Displays.list().map(\.uuid))
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                               object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.pending?.cancel()
                self?.pending = Task { @MainActor in
                    try? await Task.sleep(for: .seconds(2))
                    guard !Task.isCancelled, let self else { return }
                    let current = Set(Displays.list().map(\.uuid))
                    guard current != self.lastDisplays else { return }
                    self.lastDisplays = current
                    if let layout = self.layouts.first(where: { $0.autoRestore == true && Set($0.displays ?? []) == current }) {
                        self.restore(layout)
                    }
                    // 자동화 규칙이 자동 복원보다 나중에 실행돼 우선한다
                    Automations.displaysChanged(count: current.count)
                }
            }
        }
    }

    func delete(_ layout: Layout) {
        layouts.removeAll { $0.name == layout.name }
        write()
    }

    /// 짝지은 창을 저장한 모니터의 저장한 자리로 옮긴다
    func restore(_ layout: Layout) {
        let displays = Displays.list()
        let windows = Windows.list()
        let candidates = windows.map {
            LayoutCandidate(id: $0.id, bundleID: NSRunningApplication(processIdentifier: $0.pid)?.bundleIdentifier ?? "", title: $0.title)
        }
        for (index, id) in LayoutMatcher.match(layout.entries, to: candidates, displays: Set(displays.map(\.uuid))) {
            let entry = layout.entries[index]
            guard let display = displays.first(where: { $0.uuid == entry.displayUUID }),
                  let window = windows.first(where: { $0.id == id }) else { continue }
            _ = Windows.move(window, to: entry.frame.offsetBy(dx: display.frame.minX, dy: display.frame.minY))
        }
    }

    private func write() {
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(layouts).write(to: url)
    }
}
