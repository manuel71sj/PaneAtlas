import AppKit

enum Windows {
    struct Window: Identifiable {
        let id: CGWindowID
        let pid: pid_t
        let appName: String
        let icon: NSImage?
        /// AX 창 제목. AX와 연결되지 않으면 빈 문자열
        let title: String
        /// 전역 왼쪽 위 원점 좌표
        let frame: CGRect

        func with(frame: CGRect) -> Window {
            Window(id: id, pid: pid, appName: appName, icon: icon, title: title, frame: frame)
        }
    }

    /// 현재 Space에 보이는 일반 창(layer 0)을 앞에서부터 쌓임 순서대로 읽는다.
    /// 제목은 AX에서 읽는다(kCGWindowName은 화면 기록 권한이 없으면 비어 있음).
    static func list() -> [Window] {
        let info = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        let windows = info.filter { $0[kCGWindowLayer as String] as? Int == 0 }

        var axTitles: [CGWindowID: String] = [:]
        for pid in Set(windows.compactMap { $0[kCGWindowOwnerPID as String] as? pid_t }) {
            var value: CFTypeRef?
            AXUIElementCopyAttributeValue(AXUIElementCreateApplication(pid), kAXWindowsAttribute as CFString, &value)
            for window in value as? [AXUIElement] ?? [] {
                var id: CGWindowID = 0
                if _AXUIElementGetWindow(window, &id) == .success {
                    var title: CFTypeRef?
                    AXUIElementCopyAttributeValue(window, kAXTitleAttribute as CFString, &title)
                    axTitles[id] = title as? String ?? ""
                }
            }
        }

        return windows.map { w in
            let id = w[kCGWindowNumber as String] as! CGWindowID
            let pid = w[kCGWindowOwnerPID as String] as! pid_t
            let b = w[kCGWindowBounds as String] as? [String: CGFloat] ?? [:]
            return Window(id: id, pid: pid,
                          appName: w[kCGWindowOwnerName as String] as? String ?? "",
                          icon: NSRunningApplication(processIdentifier: pid)?.icon,
                          title: axTitles[id] ?? "",
                          frame: CGRect(x: b["X"] ?? 0, y: b["Y"] ?? 0, width: b["Width"] ?? 0, height: b["Height"] ?? 0))
        }
    }

    /// 창을 AX로 옮기고, 옮긴 뒤의 실제 프레임을 AX에서 다시 읽어 돌려준다.
    /// frame은 전역 왼쪽 위 원점 좌표(AX 좌표와 같음). CGWindowList는 바로 갱신되지 않아 AX 값을 쓴다.
    static func move(_ window: Window, to frame: CGRect) -> CGRect? {
        var value: CFTypeRef?
        AXUIElementCopyAttributeValue(AXUIElementCreateApplication(window.pid), kAXWindowsAttribute as CFString, &value)
        let ax = (value as? [AXUIElement] ?? []).first { element in
            var id: CGWindowID = 0
            return _AXUIElementGetWindow(element, &id) == .success && id == window.id
        }
        guard let ax else { return nil }
        var origin = frame.origin
        var size = frame.size
        AXUIElementSetAttributeValue(ax, kAXPositionAttribute as CFString, AXValueCreate(.cgPoint, &origin)!)
        AXUIElementSetAttributeValue(ax, kAXSizeAttribute as CFString, AXValueCreate(.cgSize, &size)!)

        var position: CFTypeRef?
        var extent: CFTypeRef?
        AXUIElementCopyAttributeValue(ax, kAXPositionAttribute as CFString, &position)
        AXUIElementCopyAttributeValue(ax, kAXSizeAttribute as CFString, &extent)
        AXValueGetValue(position as! AXValue, .cgPoint, &origin)
        AXValueGetValue(extent as! AXValue, .cgSize, &size)
        return CGRect(origin: origin, size: size)
    }

    /// 창을 맨 앞으로 가져온다: AX로 창을 올리고 그 앱을 활성화한다.
    static func raise(_ window: Window) {
        var value: CFTypeRef?
        AXUIElementCopyAttributeValue(AXUIElementCreateApplication(window.pid), kAXWindowsAttribute as CFString, &value)
        let ax = (value as? [AXUIElement] ?? []).first { element in
            var id: CGWindowID = 0
            return _AXUIElementGetWindow(element, &id) == .success && id == window.id
        }
        guard let ax else { return }
        AXUIElementPerformAction(ax, kAXRaiseAction as CFString)
        NSRunningApplication(processIdentifier: window.pid)?.activate()
    }
}
