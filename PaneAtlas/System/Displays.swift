import AppKit

enum Displays {
    struct Display {
        let number: Int
        let name: String
        let uuid: String
        /// 전역 왼쪽 위 원점 좌표
        let frame: CGRect
        /// 메뉴 막대·Dock을 뺀 영역. 전역 왼쪽 위 원점 좌표
        let visibleFrame: CGRect
    }

    /// 연결된 모니터. 번호는 NSScreen 순서(1부터)
    static func list() -> [Display] {
        let primaryHeight = NSScreen.screens[0].frame.height
        return NSScreen.screens.enumerated().map { index, screen in
            let id = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as! CGDirectDisplayID
            return Display(number: index + 1, name: screen.localizedName,
                           uuid: CFUUIDCreateString(nil, CGDisplayCreateUUIDFromDisplayID(id).takeRetainedValue()) as String,
                           frame: Geometry.flip(screen.frame, primaryHeight: primaryHeight),
                           visibleFrame: Geometry.flip(screen.visibleFrame, primaryHeight: primaryHeight))
        }
    }
}
