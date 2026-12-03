import AppKit

/// 설정한 수식 키만 눌렀다 뗀 동작이 0.3초 안에 두 번 오면 감지한다.
/// 그 사이에 다른 키(⌘C의 C 등)나 다른 수식 키가 섞이면 세지 않는다.
@MainActor
enum Hotkey {
    /// UserDefaults 키. 값은 command·option·control·shift, 없으면 command
    nonisolated static let modifierKey = "hotkeyModifier"

    private static var tapping = false
    /// 다른 키·수식 키가 섞였음. 수식 키를 모두 뗄 때까지 유지한다
    private static var mixed = false
    private static var lastRelease: TimeInterval = 0
    private static var onDoubleTap: () -> Void = {}

    /// 앱이 실행을 마친 뒤 부른다. App.init에서 등록하면 앱이 마우스·키 이벤트를 전혀 받지 못한다.
    /// 앱이 앞에 있을 때(패널이 키 창일 때)는 전역 모니터가 이벤트를 받지 못하므로 로컬 모니터도 둔다.
    static func start(onDoubleTap: @escaping () -> Void) {
        self.onDoubleTap = onDoubleTap
        let mask: NSEvent.EventTypeMask = [.flagsChanged, .keyDown]
        NSEvent.addGlobalMonitorForEvents(matching: mask) { event in
            MainActor.assumeIsolated { handle(event) }
        }
        NSEvent.addLocalMonitorForEvents(matching: mask) { event in
            MainActor.assumeIsolated { handle(event) }
            return event
        }
    }

    private static var modifier: NSEvent.ModifierFlags {
        switch UserDefaults.standard.string(forKey: modifierKey) {
        case "option": .option
        case "control": .control
        case "shift": .shift
        default: .command
        }
    }

    private static func handle(_ event: NSEvent) {
        let flags = event.modifierFlags.intersection([.command, .option, .control, .shift])
        guard event.type == .flagsChanged else {
            // 다른 키가 눌리면 지금까지의 누르기를 버리고, 수식 키를 누른 채였다면 다 뗄 때까지 무효로 둔다
            tapping = false
            lastRelease = 0
            if !flags.isEmpty { mixed = true }
            return
        }
        if flags.isEmpty {
            if tapping && !mixed {
                if event.timestamp - lastRelease < 0.3 {
                    lastRelease = 0
                    onDoubleTap()
                } else {
                    lastRelease = event.timestamp
                }
            }
            tapping = false
            mixed = false
        } else if flags == modifier && !mixed {
            tapping = true
        } else {
            tapping = false
            mixed = true
            lastRelease = 0
        }
    }
}
