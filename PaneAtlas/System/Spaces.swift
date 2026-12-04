import AppKit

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
    }

    /// 숫자 1~9의 가상 키 코드
    private static let digitKeys: [CGKeyCode] = [18, 19, 20, 21, 23, 22, 26, 28, 25]

    static func list() -> [Space] {
        var spaces: [Space] = []
        var desktop = 0
        for display in CGSCopyManagedDisplaySpaces(CGSMainConnectionID()) as! [[String: Any]] {
            let uuid = display["Display Identifier"] as? String ?? ""
            let current = (display["Current Space"] as? [String: Any])?["ManagedSpaceID"] as? Int
            for s in display["Spaces"] as? [[String: Any]] ?? [] {
                let id = s["ManagedSpaceID"] as! Int
                let isFullScreen = s["type"] as? Int == 4
                if !isFullScreen { desktop += 1 }
                spaces.append(Space(id: id, displayUUID: uuid, isCurrent: id == current,
                                    isFullScreen: isFullScreen, fullScreenPID: s["pid"] as? pid_t,
                                    desktopNumber: isFullScreen ? nil : desktop))
            }
        }
        return spaces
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
