import AppKit

struct SpaceLocation: Hashable {
    let displayUUID: String
    let spaceIndex: Int
}

enum Spaces {
    struct Space: Identifiable {
        let id: Int
        /// 이 Space가 속한 모니터의 UUID
        let displayUUID: String
        let isCurrent: Bool
        let isFullScreen: Bool
        let fullScreenPID: pid_t?
        /// 「데스크탑 n으로 전환」의 n. 일반 데스크탑만 모든 모니터에 걸쳐 앞에서부터 센다.
        let desktopNumber: Int?
        /// 이 모니터 안에서 일반 데스크탑 순번(1부터). 전체 화면은 nil
        let spaceIndex: Int?
    }

    /// 숫자 1~9의 가상 키 코드
    private static let digitKeys: [CGKeyCode] = [18, 19, 20, 21, 23, 22, 26, 28, 25]

    static func list() -> [Space] {
        var spaces: [Space] = []
        var desktop = 0
        for display in CGSCopyManagedDisplaySpaces(CGSMainConnectionID()) as! [[String: Any]] {
            let uuid = display["Display Identifier"] as? String ?? ""
            let current = (display["Current Space"] as? [String: Any])?["ManagedSpaceID"] as? Int
            var spaceIndex = 0
            for s in display["Spaces"] as? [[String: Any]] ?? [] {
                let id = s["ManagedSpaceID"] as! Int
                let isFullScreen = s["type"] as? Int == 4
                if !isFullScreen {
                    desktop += 1
                    spaceIndex += 1
                }
                spaces.append(Space(id: id, displayUUID: uuid, isCurrent: id == current,
                                    isFullScreen: isFullScreen, fullScreenPID: s["pid"] as? pid_t,
                                    desktopNumber: isFullScreen ? nil : desktop,
                                    spaceIndex: isFullScreen ? nil : spaceIndex))
            }
        }
        return spaces
    }

    /// `AppleSymbolicHotKeys` 딕셔너리에서 켜져 있는 「데스크탑 n으로 전환」(1...9, 키 118~126) 번호를 꺼낸다.
    static func enabledDesktopNumbers(from hotkeys: [String: Any]) -> Set<Int> {
        Set((1...9).filter { n in
            (hotkeys[String(118 + n - 1)] as? [String: Any])?["enabled"] as? Bool == true
        })
    }

    /// 시스템 설정에서 켜져 있는 「데스크탑 n으로 전환」(1...9) 단축키 번호 집합
    static func enabledDesktopNumbers() -> Set<Int> {
        let domain = "com.apple.symbolichotkeys" as CFString
        CFPreferencesAppSynchronize(domain)
        let hotkeys = CFPreferencesCopyAppValue("AppleSymbolicHotKeys" as CFString, domain) as? [String: Any] ?? [:]
        return enabledDesktopNumbers(from: hotkeys)
    }

    private static func canSwitch(to space: Space, enabledDesktops: Set<Int>) -> Bool {
        guard !space.isFullScreen, let n = space.desktopNumber, (1...9).contains(n) else { return false }
        return enabledDesktops.contains(n)
    }

    /// 현재 접근할 수 있는 일반 데스크탑 위치 집합과 전환이 필요한 비활성 일반 데스크탑 목록.
    /// 시작 Space에서 다른 데스크탑으로 이동했다가 되돌아올 수 없는 모니터는 비활성 전환에서 제외한다.
    static func accessibleSpaces(in spaces: [Space], enabledDesktops: Set<Int>) -> (locations: Set<SpaceLocation>, switchableInactive: [Space]) {
        var initialByDisplay: [String: Space] = [:]
        for space in spaces where space.isCurrent {
            initialByDisplay[space.displayUUID] = space
        }
        var locations = Set<SpaceLocation>()
        var switchableInactive: [Space] = []
        for space in spaces {
            guard !space.isFullScreen, let spaceIndex = space.spaceIndex else { continue }
            if space.isCurrent {
                locations.insert(SpaceLocation(displayUUID: space.displayUUID, spaceIndex: spaceIndex))
            } else {
                let canReturn = initialByDisplay[space.displayUUID]
                    .map { !$0.isFullScreen && canSwitch(to: $0, enabledDesktops: enabledDesktops) } == true
                if canReturn && canSwitch(to: space, enabledDesktops: enabledDesktops) {
                    locations.insert(SpaceLocation(displayUUID: space.displayUUID, spaceIndex: spaceIndex))
                    switchableInactive.append(space)
                }
            }
        }
        return (locations, switchableInactive)
    }

    /// 해당 Space로 전환하고 실제 전환이 확인될 때까지 100ms 간격으로 최대 15회 확인한 뒤 200ms 안정화 대기한다.
    @discardableResult
    static func switchAndWait(to space: Space) async -> Bool {
        guard let latest = list().first(where: { $0.id == space.id }) else { return false }
        if latest.isCurrent { return true }
        switchTo(latest)
        for _ in 0..<15 {
            try? await Task.sleep(for: .milliseconds(100))
            if list().contains(where: { $0.id == space.id && $0.isCurrent }) {
                try? await Task.sleep(for: .milliseconds(200))
                return list().contains(where: { $0.id == space.id && $0.isCurrent })
            }
        }
        return false
    }

    /// 일반 데스크탑은 「데스크탑 n으로 전환」 단축키(⌃숫자)를 합성하고, 전체 화면은 그 앱을 활성화한다.
    static func switchTo(_ space: Space) {
        if space.isFullScreen {
            _ = space.fullScreenPID.flatMap { NSRunningApplication(processIdentifier: $0) }?.activate()
            return
        }
        let n = space.desktopNumber!
        guard n <= digitKeys.count else { return }
        let source = CGEventSource(stateID: .hidSystemState)
        for down in [true, false] {
            let event = CGEvent(keyboardEventSource: source, virtualKey: digitKeys[n - 1], keyDown: down)!
            event.flags = .maskControl
            event.post(tap: .cghidEventTap)
        }
    }

    /// 창 제목 막대를 붙잡은 채 「데스크탑 n으로 전환」을 보내 창을 그 데스크탑으로 옮긴다(0단계 8번).
    /// windowFrame은 전역 왼쪽 위 원점 좌표. 옮기는 동안 포인터가 움직이고 그 모니터도 목표 데스크탑으로 넘어간다.
    static func carry(windowFrame frame: CGRect, to space: Space) async {
        let grip = CGPoint(x: frame.midX, y: frame.minY + 12)
        let dragged = CGPoint(x: grip.x + 5, y: grip.y)
        let source = CGEventSource(stateID: .hidSystemState)
        func mouse(_ type: CGEventType, _ point: CGPoint) {
            CGEvent(mouseEventSource: source, mouseType: type, mouseCursorPosition: point, mouseButton: .left)!
                .post(tap: .cghidEventTap)
        }
        mouse(.mouseMoved, grip)
        try? await Task.sleep(for: .milliseconds(200))
        mouse(.leftMouseDown, grip)
        try? await Task.sleep(for: .milliseconds(200))
        mouse(.leftMouseDragged, dragged)
        try? await Task.sleep(for: .milliseconds(200))
        switchTo(space)
        try? await Task.sleep(for: .seconds(1))
        mouse(.leftMouseUp, dragged)
    }
}
