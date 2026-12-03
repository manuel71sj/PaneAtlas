import ApplicationServices
import os

enum Permission {
    /// 손쉬운 사용 권한이 없으면 시스템 안내 창을 띄우고, 현재 허용 여부를 돌려준다.
    static func requestAccessibility() -> Bool {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        let trusted = AXIsProcessTrustedWithOptions(options)
        Logger(subsystem: "com.paneatlas.mac", category: "permission")
            .info("accessibility trusted: \(trusted)")
        return trusted
    }
}
