import AppKit
import os

enum Spaces {
    struct Space: Identifiable {
        let id: Int
        let display: String
        let isCurrent: Bool
        let isFullScreen: Bool
        let fullScreenPID: pid_t?
        /// 「데스크탑 n으로 전환」의 n. 일반 데스크탑만 모든 모니터에 걸쳐 앞에서부터 센다.
        let desktopNumber: Int?
    }

    private static let logger = Logger(subsystem: "com.paneatlas.mac", category: "spaces")
    /// 숫자 1~9의 가상 키 코드
    private static let digitKeys: [CGKeyCode] = [18, 19, 20, 21, 23, 22, 26, 28, 25]

    static func list() -> [Space] {
        var names: [String: String] = [:]
        for screen in NSScreen.screens {
            let id = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as! CGDirectDisplayID
            names[CFUUIDCreateString(nil, CGDisplayCreateUUIDFromDisplayID(id).takeRetainedValue()) as String] = screen.localizedName
        }

        var spaces: [Space] = []
        var desktop = 0
        for display in CGSCopyManagedDisplaySpaces(CGSMainConnectionID()) as! [[String: Any]] {
            let uuid = display["Display Identifier"] as? String ?? "?"
            let current = (display["Current Space"] as? [String: Any])?["ManagedSpaceID"] as? Int
            for s in display["Spaces"] as? [[String: Any]] ?? [] {
                let id = s["ManagedSpaceID"] as! Int
                let isFullScreen = s["type"] as? Int == 4
                if !isFullScreen { desktop += 1 }
                spaces.append(Space(id: id, display: names[uuid] ?? uuid, isCurrent: id == current,
                                    isFullScreen: isFullScreen, fullScreenPID: s["pid"] as? pid_t,
                                    desktopNumber: isFullScreen ? nil : desktop))
            }
        }
        return spaces
    }

    static func label(_ space: Space) -> String {
        let kind = space.isFullScreen
            ? "전체 화면 " + (space.fullScreenPID.flatMap { NSRunningApplication(processIdentifier: $0)?.localizedName } ?? "?")
            : "데스크탑 \(space.desktopNumber!)"
        return "\(space.display) · \(kind)\(space.isCurrent ? " (현재)" : "")"
    }

    static func log() {
        for space in list() {
            logger.notice("space id=\(space.id) \(label(space), privacy: .public)")
        }
    }

    /// 일반 데스크탑은 「데스크탑 n으로 전환」 단축키(⌃숫자)를 합성하고, 전체 화면은 그 앱을 활성화한다.
    static func switchTo(_ space: Space) {
        if space.isFullScreen {
            let app = space.fullScreenPID.flatMap { NSRunningApplication(processIdentifier: $0) }
            let activated = app?.activate() ?? false
            logger.notice("switch \(label(space), privacy: .public): activate=\(activated)")
            return
        }
        let n = space.desktopNumber!
        guard n <= digitKeys.count else {
            logger.notice("switch \(label(space), privacy: .public): 숫자 키가 없는 번호")
            return
        }
        let source = CGEventSource(stateID: .hidSystemState)
        for down in [true, false] {
            let event = CGEvent(keyboardEventSource: source, virtualKey: digitKeys[n - 1], keyDown: down)!
            event.flags = .maskControl
            event.post(tap: .cghidEventTap)
        }
        logger.notice("switch \(label(space), privacy: .public): ⌃\(n) 합성")
    }
}
