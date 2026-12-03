import AppKit

enum Displays {
    struct Display {
        let number: Int
        let name: String
        /// 전역 왼쪽 위 원점 좌표
        let frame: CGRect
    }

    /// 연결된 모니터. 번호는 NSScreen 순서(1부터)
    static func list() -> [Display] {
        let primaryHeight = NSScreen.screens[0].frame.height
        return NSScreen.screens.enumerated().map { index, screen in
            Display(number: index + 1, name: screen.localizedName,
                    frame: Geometry.flip(screen.frame, primaryHeight: primaryHeight))
        }
    }
}
