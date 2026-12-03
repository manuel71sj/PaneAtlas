import AppKit
import IOKit.hid
import os

@MainActor
enum Hotkey {
    private static let logger = Logger(subsystem: "com.paneatlas.mac", category: "hotkey")
    private static var commandDown = false
    private static var lastRelease: TimeInterval = 0

    /// ⌘만 눌렀다 떼는 동작이 0.3초 안에 두 번 오면 감지한다.
    static func start() {
        logger.notice("input monitoring access: \(IOHIDCheckAccess(kIOHIDRequestTypeListenEvent).rawValue)")
        let monitor = NSEvent.addGlobalMonitorForEvents(matching: .flagsChanged) { event in
            let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            MainActor.assumeIsolated { handle(flags: flags, timestamp: event.timestamp) }
        }
        logger.notice("global flagsChanged monitor: \(monitor != nil)")
    }

    private static func handle(flags: NSEvent.ModifierFlags, timestamp: TimeInterval) {
        if flags == .command {
            commandDown = true
        } else if flags.isEmpty && commandDown {
            commandDown = false
            if timestamp - lastRelease < 0.3 {
                lastRelease = 0
                logger.notice("⌘ 두 번 감지")
            } else {
                lastRelease = timestamp
            }
        } else {
            commandDown = false
            lastRelease = 0
        }
    }
}
