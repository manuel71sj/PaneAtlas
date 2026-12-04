import AppKit

/// 한 번 실행하는 격자 정리
@MainActor
enum Tiling {
    /// 현재 Space에서 이 모니터에 있는 창을 지금 위치 순서(위→아래, 왼→오른쪽)로 격자 칸에 채운다.
    /// 실제로 옮겨진 창(옮기기 전 모습)과 AX로 읽은 옮긴 뒤 프레임을 돌려준다
    @discardableResult
    static func tile(_ display: Displays.Display) -> [(window: Windows.Window, moved: CGRect)] {
        let windows = Windows.list()
            .filter { display.frame.contains(CGPoint(x: $0.frame.midX, y: $0.frame.midY)) }
            .sorted { ($0.frame.minY, $0.frame.minX) < ($1.frame.minY, $1.frame.minX) }
        var result: [(window: Windows.Window, moved: CGRect)] = []
        for (window, frame) in zip(windows, Geometry.tilingFrames(count: windows.count, visible: display.visibleFrame)) {
            if let moved = Windows.move(window, to: frame), moved != window.frame {
                result.append((window, moved))
            }
        }
        return result
    }

    /// 마우스가 있는 모니터
    static func mouseDisplay() -> Displays.Display? {
        let mouse = NSEvent.mouseLocation
        let point = CGPoint(x: mouse.x, y: (NSScreen.screens.first?.frame.height ?? 0) - mouse.y)
        return Displays.list().first { $0.frame.contains(point) }
    }
}
