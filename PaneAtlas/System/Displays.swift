import AppKit
import os

enum Displays {
    /// 연결된 모니터마다 이름·displayID·UUID·좌표(NSScreen 기준)·회전각을 로그로 남긴다.
    static func log() {
        let logger = Logger(subsystem: "com.paneatlas.mac", category: "displays")
        for screen in NSScreen.screens {
            let id = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as! CGDirectDisplayID
            let uuid = CFUUIDCreateString(nil, CGDisplayCreateUUIDFromDisplayID(id).takeRetainedValue()) as String
            let f = screen.frame
            logger.info("display \(screen.localizedName, privacy: .public) id=\(id) uuid=\(uuid, privacy: .public) frame=(\(f.minX), \(f.minY), \(f.width), \(f.height)) rotation=\(CGDisplayRotation(id))")
        }
    }
}
