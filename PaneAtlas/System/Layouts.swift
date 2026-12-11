import AppKit

/// 저장된 레이아웃. 창 위치는 그 모니터의 왼쪽 위 기준이라 모니터 배치가 바뀌어도 같은 모니터의 같은 자리로 복원된다.
struct Layout: Codable, Identifiable {
    struct Entry: Codable {
        let bundleID: String
        let title: String
        let displayUUID: String
        /// 이 모니터의 일반 데스크탑 순번(1부터). nil이면 예전 레이아웃
        var spaceIndex: Int? = nil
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
    var displayUUID: String? = nil
    var spaceIndex: Int? = nil
}

enum LayoutMatcher {
    private static func isSameSpace(_ entry: Layout.Entry, _ window: LayoutCandidate) -> Bool {
        entry.spaceIndex != nil && window.displayUUID == entry.displayUUID && window.spaceIndex == entry.spaceIndex
    }

    /// 레이아웃 항목과 현재 창을 짝짓는다. ① 같은 Space+제목 ② 제목 ③ 같은 Space+앱 ④ 같은 앱 순서대로,
    /// 지금 없는 모니터와 접근할 수 없는 Space의 항목은 건너뛴다. (항목 번호, 창 id)를 돌려준다
    static func match(_ entries: [Layout.Entry],
                      to windows: [LayoutCandidate],
                      displays: Set<String>,
                      availableSpaces: Set<SpaceLocation>? = nil) -> [(entry: Int, window: CGWindowID)] {
        let eligible = entries.indices.filter { index in
            let entry = entries[index]
            guard displays.contains(entry.displayUUID) else { return false }
            if let availableSpaces {
                guard let spaceIndex = entry.spaceIndex,
                      availableSpaces.contains(SpaceLocation(displayUUID: entry.displayUUID, spaceIndex: spaceIndex)) else {
                    return false
                }
            }
            return true
        }
        let predicates: [(Layout.Entry, LayoutCandidate) -> Bool] = [
            { isSameSpace($0, $1) && $1.bundleID == $0.bundleID && $1.title == $0.title },
            { $1.bundleID == $0.bundleID && $1.title == $0.title },
            { isSameSpace($0, $1) && $1.bundleID == $0.bundleID },
            { $1.bundleID == $0.bundleID },
        ]
        var used = Set<CGWindowID>()
        var result: [(entry: Int, window: CGWindowID)] = []
        var pending = eligible
        for matches in predicates {
            var next: [Int] = []
            for index in pending {
                let entry = entries[index]
                if let window = windows.first(where: { !used.contains($0.id) && matches(entry, $0) }) {
                    used.insert(window.id)
                    result.append((index, window.id))
                } else {
                    next.append(index)
                }
            }
            pending = next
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
    /// 진행 중인 저장·복원 작업. 마우스·키보드 합성이 겹치지 않게 한 번에 하나씩 실행한다
    @ObservationIgnored private var activeTask: Task<Void, Never>?
    /// 직전 모니터 구성. 해상도·배율만 바뀐 알림에는 복원하지 않으려고 둔다
    @ObservationIgnored private var lastDisplays = Set<String>()

    private let url = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("PaneAtlas/layouts.json")

    private init() {
        layouts = (try? JSONDecoder().decode([Layout].self, from: Data(contentsOf: url))) ?? []
    }

    private func serialized(_ work: @MainActor @Sendable @escaping () async -> Void) async {
        while let running = activeTask {
            await running.value
            if Task.isCancelled { return }
        }
        let task = Task { @MainActor in
            defer { activeTask = nil }
            await work()
        }
        activeTask = task
        await task.value
    }

    /// 모든 일반 데스크탑의 창을 이 이름으로 저장한다. 같은 이름이 있으면 바꾼다
    func save(name: String) async {
        await serialized {
            await self.performSave(name: name)
        }
    }

    private func performSave(name: String) async {
        let displays = Displays.list()
        let displaySet = Set(displays.map(\.uuid))
        let spaces = Spaces.list()
        let enabledDesktops = Spaces.enabledDesktopNumbers()
        let (_, switchableInactive) = Spaces.accessibleSpaces(in: spaces, enabledDesktops: enabledDesktops)
        let initialSpaces = Dictionary(spaces.filter(\.isCurrent).map { ($0.displayUUID, $0) },
                                       uniquingKeysWith: { first, _ in first })
        var currentSpaceIndexByDisplay: [String: Int] = [:]
        for space in spaces where space.isCurrent && !space.isFullScreen {
            if let spaceIndex = space.spaceIndex {
                currentSpaceIndexByDisplay[space.displayUUID] = spaceIndex
            }
        }

        var entries: [Layout.Entry] = []
        var seenIDs = Set<CGWindowID>()
        for window in Windows.list() {
            let center = CGPoint(x: window.frame.midX, y: window.frame.midY)
            guard let display = displays.first(where: { $0.frame.contains(center) }),
                  initialSpaces[display.uuid]?.isFullScreen != true,
                  let bundleID = NSRunningApplication(processIdentifier: window.pid)?.bundleIdentifier,
                  seenIDs.insert(window.id).inserted else { continue }
            entries.append(Layout.Entry(bundleID: bundleID, title: window.title, displayUUID: display.uuid,
                                        spaceIndex: currentSpaceIndexByDisplay[display.uuid],
                                        frame: window.frame.offsetBy(dx: -display.frame.minX, dy: -display.frame.minY)))
        }

        var aborted = false
        for space in switchableInactive {
            guard displaysUnchanged(displaySet) else {
                aborted = true
                break
            }
            guard let targetDisplay = displays.first(where: { $0.uuid == space.displayUUID }),
                  let spaceIndex = space.spaceIndex else { continue }
            guard await Spaces.switchAndWait(to: space) else {
                aborted = true
                continue
            }
            guard displaysUnchanged(displaySet) else {
                aborted = true
                break
            }
            for window in Windows.list() {
                let center = CGPoint(x: window.frame.midX, y: window.frame.midY)
                guard targetDisplay.frame.contains(center),
                      let bundleID = NSRunningApplication(processIdentifier: window.pid)?.bundleIdentifier,
                      seenIDs.insert(window.id).inserted else { continue }
                entries.append(Layout.Entry(bundleID: bundleID, title: window.title, displayUUID: targetDisplay.uuid,
                                            spaceIndex: spaceIndex,
                                            frame: window.frame.offsetBy(dx: -targetDisplay.frame.minX, dy: -targetDisplay.frame.minY)))
            }
        }

        await returnToInitialSpaces(initialSpaces)

        guard !aborted, displaysUnchanged(displaySet) else { return }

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
                        await self.restore(layout, expectedDisplays: current)
                        guard Set(Displays.list().map(\.uuid)) == current else { return }
                    }
                    // 자동화 규칙이 자동 복원보다 나중에 실행돼 우선한다
                    await Automations.displaysChanged(displays: current)
                }
            }
        }
    }

    func delete(_ layout: Layout) {
        layouts.removeAll { $0.name == layout.name }
        write()
    }

    /// 짝지은 창을 저장한 모니터·데스크탑의 저장한 자리로 옮긴다
    func restore(_ layout: Layout, expectedDisplays: Set<String>? = nil) async {
        await serialized {
            if let expectedDisplays, !self.displaysUnchanged(expectedDisplays) { return }
            await self.performRestore(layout)
        }
    }

    private func performRestore(_ layout: Layout) async {
        if !layout.entries.contains(where: { $0.spaceIndex != nil }) {
            restoreLegacy(layout)
            return
        }

        let displays = Displays.list()
        let displaySet = Set(displays.map(\.uuid))
        let spaces = Spaces.list()
        let enabledDesktops = Spaces.enabledDesktopNumbers()
        let (_, switchableInactive) = Spaces.accessibleSpaces(in: spaces, enabledDesktops: enabledDesktops)
        let initialSpaces = Dictionary(spaces.filter(\.isCurrent).map { ($0.displayUUID, $0) },
                                       uniquingKeysWith: { first, _ in first })
        var spaceByLocation: [SpaceLocation: Spaces.Space] = [:]
        var currentSpaceIndexByDisplay: [String: Int] = [:]
        for space in spaces where !space.isFullScreen {
            if let spaceIndex = space.spaceIndex {
                spaceByLocation[SpaceLocation(displayUUID: space.displayUUID, spaceIndex: spaceIndex)] = space
                if space.isCurrent {
                    currentSpaceIndexByDisplay[space.displayUUID] = spaceIndex
                }
            }
        }

        let (candidates, reachableLocations) = await collectCandidates(displays: displays,
                                                                       displaySet: displaySet,
                                                                       currentSpaceIndexByDisplay: currentSpaceIndexByDisplay,
                                                                       switchableInactive: switchableInactive)
        if displaysUnchanged(displaySet) {
            let matches = LayoutMatcher.match(layout.entries, to: candidates, displays: displaySet, availableSpaces: reachableLocations)
            var inPlace: [(entry: Layout.Entry, candidate: LayoutCandidate)] = []
            var toMove: [(entry: Layout.Entry, candidate: LayoutCandidate)] = []
            for (entryIndex, windowID) in matches {
                let entry = layout.entries[entryIndex]
                guard let candidate = candidates.first(where: { $0.id == windowID }),
                      let targetSpaceIndex = entry.spaceIndex else { continue }
                if candidate.displayUUID == entry.displayUUID && candidate.spaceIndex == targetSpaceIndex {
                    inPlace.append((entry, candidate))
                } else {
                    toMove.append((entry, candidate))
                }
            }

            for (entry, candidate) in toMove {
                guard displaysUnchanged(displaySet) else { break }
                await moveAcrossSpaces(entry: entry, candidate: candidate, displays: displays, displaySet: displaySet, spaceByLocation: spaceByLocation)
            }
            if displaysUnchanged(displaySet) {
                await placeInCurrentSpaces(inPlace, displays: displays, displaySet: displaySet, spaceByLocation: spaceByLocation)
            }
        }
        await returnToInitialSpaces(initialSpaces)
    }

    private func displaysUnchanged(_ expected: Set<String>) -> Bool {
        Set(Displays.list().map(\.uuid)) == expected
    }

    private func restoreLegacy(_ layout: Layout) {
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

    private func collectCandidates(displays: [Displays.Display],
                                   displaySet: Set<String>,
                                   currentSpaceIndexByDisplay: [String: Int],
                                   switchableInactive: [Spaces.Space]) async -> (candidates: [LayoutCandidate], reachable: Set<SpaceLocation>) {
        var candidates: [LayoutCandidate] = []
        var reachable = Set(currentSpaceIndexByDisplay.map { SpaceLocation(displayUUID: $0.key, spaceIndex: $0.value) })
        var seenIDs = Set<CGWindowID>()
        for window in Windows.list() {
            let center = CGPoint(x: window.frame.midX, y: window.frame.midY)
            guard let display = displays.first(where: { $0.frame.contains(center) }),
                  let spaceIndex = currentSpaceIndexByDisplay[display.uuid],
                  seenIDs.insert(window.id).inserted else { continue }
            candidates.append(LayoutCandidate(
                id: window.id,
                bundleID: NSRunningApplication(processIdentifier: window.pid)?.bundleIdentifier ?? "",
                title: window.title,
                displayUUID: display.uuid,
                spaceIndex: spaceIndex
            ))
        }
        for space in switchableInactive {
            guard displaysUnchanged(displaySet) else { break }
            guard let targetDisplay = displays.first(where: { $0.uuid == space.displayUUID }),
                  let spaceIndex = space.spaceIndex,
                  await Spaces.switchAndWait(to: space) else { continue }
            guard displaysUnchanged(displaySet) else { break }
            reachable.insert(SpaceLocation(displayUUID: targetDisplay.uuid, spaceIndex: spaceIndex))
            for window in Windows.list() {
                let center = CGPoint(x: window.frame.midX, y: window.frame.midY)
                guard targetDisplay.frame.contains(center),
                      seenIDs.insert(window.id).inserted else { continue }
                candidates.append(LayoutCandidate(
                    id: window.id,
                    bundleID: NSRunningApplication(processIdentifier: window.pid)?.bundleIdentifier ?? "",
                    title: window.title,
                    displayUUID: targetDisplay.uuid,
                    spaceIndex: spaceIndex
                ))
            }
        }
        return (candidates, reachable)
    }

    private func moveAcrossSpaces(entry: Layout.Entry,
                                  candidate: LayoutCandidate,
                                  displays: [Displays.Display],
                                  displaySet: Set<String>,
                                  spaceByLocation: [SpaceLocation: Spaces.Space]) async {
        guard let sourceDisplayUUID = candidate.displayUUID,
              let sourceSpaceIndex = candidate.spaceIndex,
              let sourceSpace = spaceByLocation[SpaceLocation(displayUUID: sourceDisplayUUID, spaceIndex: sourceSpaceIndex)],
              let targetSpaceIndex = entry.spaceIndex,
              let targetSpace = spaceByLocation[SpaceLocation(displayUUID: entry.displayUUID, spaceIndex: targetSpaceIndex)],
              let targetDisplay = displays.first(where: { $0.uuid == entry.displayUUID }) else { return }

        guard await Spaces.switchAndWait(to: sourceSpace), displaysUnchanged(displaySet) else { return }
        guard let window = Windows.list().first(where: { $0.id == candidate.id }) else { return }

        var dragFrame = window.frame
        if !targetDisplay.frame.contains(CGPoint(x: window.frame.midX, y: window.frame.midY)) {
            let onDisplay = Geometry.dropFrame(zone: .free,
                                               window: CGRect(origin: targetDisplay.visibleFrame.origin, size: window.frame.size),
                                               visible: targetDisplay.visibleFrame)
            guard let moved = Windows.move(window, to: onDisplay),
                  targetDisplay.frame.contains(CGPoint(x: moved.midX, y: moved.midY)) else { return }
            dragFrame = moved
            try? await Task.sleep(for: .milliseconds(300))
            guard displaysUnchanged(displaySet) else { return }
        }

        guard let latestTarget = Spaces.list().first(where: { $0.id == targetSpace.id }) else { return }
        if !latestTarget.isCurrent {
            Windows.raise(window)
            try? await Task.sleep(for: .milliseconds(300))
            guard displaysUnchanged(displaySet),
                  let carryTarget = Spaces.list().first(where: { $0.id == targetSpace.id }) else { return }
            await Spaces.carry(windowFrame: dragFrame, to: carryTarget)
            try? await Task.sleep(for: .milliseconds(200))
            guard displaysUnchanged(displaySet),
                  Spaces.list().contains(where: { $0.id == targetSpace.id && $0.isCurrent }),
                  Windows.list().contains(where: {
                      $0.id == candidate.id && targetDisplay.frame.contains(CGPoint(x: $0.frame.midX, y: $0.frame.midY))
                  }) else { return }
        }

        _ = Windows.move(window, to: entry.frame.offsetBy(dx: targetDisplay.frame.minX, dy: targetDisplay.frame.minY))
    }

    private func placeInCurrentSpaces(_ items: [(entry: Layout.Entry, candidate: LayoutCandidate)],
                                      displays: [Displays.Display],
                                      displaySet: Set<String>,
                                      spaceByLocation: [SpaceLocation: Spaces.Space]) async {
        var groups: [(location: SpaceLocation, items: [(entry: Layout.Entry, candidate: LayoutCandidate)])] = []
        var groupIndices: [SpaceLocation: Int] = [:]
        for item in items {
            guard let spaceIndex = item.entry.spaceIndex else { continue }
            let location = SpaceLocation(displayUUID: item.entry.displayUUID, spaceIndex: spaceIndex)
            if let groupIndex = groupIndices[location] {
                groups[groupIndex].items.append(item)
            } else {
                groupIndices[location] = groups.count
                groups.append((location, [item]))
            }
        }
        for group in groups {
            guard displaysUnchanged(displaySet) else { return }
            guard let targetSpace = spaceByLocation[group.location],
                  let display = displays.first(where: { $0.uuid == group.location.displayUUID }),
                  await Spaces.switchAndWait(to: targetSpace),
                  displaysUnchanged(displaySet) else { continue }
            let currentWindows = Windows.list()
            for (entry, candidate) in group.items {
                guard let window = currentWindows.first(where: { $0.id == candidate.id }) else { continue }
                _ = Windows.move(window, to: entry.frame.offsetBy(dx: display.frame.minX, dy: display.frame.minY))
            }
        }
    }

    private func returnToInitialSpaces(_ initialSpaces: [String: Spaces.Space]) async {
        let latestSpaces = Spaces.list()
        for (displayUUID, initial) in initialSpaces {
            guard let current = latestSpaces.first(where: { $0.displayUUID == displayUUID && $0.isCurrent }),
                  current.id != initial.id,
                  let target = latestSpaces.first(where: { $0.id == initial.id }) else { continue }
            _ = await Spaces.switchAndWait(to: target)
        }
    }

    private func write() {
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(layouts).write(to: url)
    }
}
