import AppKit
import os

enum Windows {
    enum Placement { case nextScreen, leftHalf, rightHalf, full }

    private static let logger = Logger(subsystem: "com.paneatlas.mac", category: "windows")

    struct Window: Identifiable {
        let id: CGWindowID
        let appName: String
        let icon: NSImage?
        /// AX 창 제목. AX와 연결되지 않으면 빈 문자열
        let title: String
        /// 전역 왼쪽 위 원점 좌표
        let frame: CGRect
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
            return Window(id: id,
                          appName: w[kCGWindowOwnerName as String] as? String ?? "",
                          icon: NSRunningApplication(processIdentifier: pid)?.icon,
                          title: axTitles[id] ?? "",
                          frame: CGRect(x: b["X"] ?? 0, y: b["Y"] ?? 0, width: b["Width"] ?? 0, height: b["Height"] ?? 0))
        }
    }

    /// 맨 앞 앱의 포커스 창을 AX로 옮긴다. 목표 영역은 모니터의 visibleFrame 기준이다.
    static func moveFrontmost(_ placement: Placement) {
        guard let app = NSWorkspace.shared.frontmostApplication else { return }
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(AXUIElementCreateApplication(app.processIdentifier), kAXFocusedWindowAttribute as CFString, &value) == .success else {
            logger.notice("move: \(app.localizedName ?? "?", privacy: .public) 포커스 창 없음")
            return
        }
        let window = value as! AXUIElement

        // AX는 주 모니터 왼쪽 위 원점(y 아래로 증가), NSScreen은 왼쪽 아래 원점(y 위로 증가)
        let primaryHeight = NSScreen.screens[0].frame.height
        let ax = axFrame(window)
        let current = CGRect(x: ax.minX, y: primaryHeight - ax.maxY, width: ax.width, height: ax.height)

        let screens = NSScreen.screens
        let index = screens.firstIndex { $0.frame.contains(CGPoint(x: current.midX, y: current.midY)) } ?? 0
        let v = screens[index].visibleFrame
        let target: CGRect
        switch placement {
        case .nextScreen:
            let next = screens[(index + 1) % screens.count].visibleFrame
            target = CGRect(x: next.minX, y: next.maxY - current.height, width: current.width, height: current.height)
        case .leftHalf:
            target = CGRect(x: v.minX, y: v.minY, width: v.width / 2, height: v.height)
        case .rightHalf:
            target = CGRect(x: v.midX, y: v.minY, width: v.width / 2, height: v.height)
        case .full:
            target = v
        }

        var origin = CGPoint(x: target.minX, y: primaryHeight - target.maxY)
        var size = target.size
        AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, AXValueCreate(.cgPoint, &origin)!)
        AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, AXValueCreate(.cgSize, &size)!)

        let result = axFrame(window)
        logger.notice("move \(String(describing: placement), privacy: .public): \(app.localizedName ?? "?", privacy: .public) AX \(String(describing: ax), privacy: .public) → 목표 AX (\(origin.x), \(origin.y), \(size.width), \(size.height)) → 결과 AX \(String(describing: result), privacy: .public)")
    }

    private static func axFrame(_ window: AXUIElement) -> CGRect {
        var position: CFTypeRef?
        var size: CFTypeRef?
        AXUIElementCopyAttributeValue(window, kAXPositionAttribute as CFString, &position)
        AXUIElementCopyAttributeValue(window, kAXSizeAttribute as CFString, &size)
        var origin = CGPoint.zero
        var extent = CGSize.zero
        AXValueGetValue(position as! AXValue, .cgPoint, &origin)
        AXValueGetValue(size as! AXValue, .cgSize, &extent)
        return CGRect(origin: origin, size: extent)
    }
}
