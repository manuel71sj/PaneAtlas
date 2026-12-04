import AppKit
import SwiftUI

/// 지도 패널: 테두리 없는 NSPanel. 마우스가 있는 모니터 가운데에 열고 Esc·바깥 클릭으로 닫는다.
@MainActor
final class MapPanel: NSPanel {
    static let shared = MapPanel()
    /// `/` 키로 검색 칸에 포커스를 옮긴다. MapView가 설정한다
    var focusSearch: () -> Void = {}
    /// ⌘Z로 지도에서 한 이동을 되돌린다. 처리했으면 true. MapView가 설정한다
    var undo: () -> Bool = { false }

    private init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        hidesOnDeactivate = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        // 지도가 열린 채 모니터가 연결·해제되면 다시 그린다
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                               object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                if let self, self.isVisible { self.show() }
            }
        }
    }

    override var canBecomeKey: Bool { true }

    /// Esc·⌘Z·`/`. SwiftUI 내용이 첫 응답자라 cancelOperation이 불리지 않으므로 이벤트를 먼저 본다.
    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown && event.keyCode == 53 {
            close()
            return
        }
        if event.type == .keyDown && event.charactersIgnoringModifiers == "z"
            && event.modifierFlags.intersection([.command, .shift, .option, .control]) == .command && undo() {
            return
        }
        // 검색 칸에 입력 중이 아니면 `/`로 검색 칸에 포커스
        if event.type == .keyDown && event.charactersIgnoringModifiers == "/" && !(firstResponder is NSTextView) {
            focusSearch()
            return
        }
        super.sendEvent(event)
    }

    /// 다른 곳을 누르면 키 창에서 물러나며 닫힌다
    override func resignKey() {
        super.resignKey()
        close()
    }

    func toggle() {
        if isVisible {
            close()
        } else {
            show()
        }
    }

    /// 마우스가 있는 모니터 가운데에 열고, 모니터·창·Space를 새로 읽어 그린다
    private func show() {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.screens[0]
        let visible = screen.visibleFrame
        let size = CGSize(width: visible.width * 0.8, height: visible.height * 0.7)
        setFrame(CGRect(x: visible.midX - size.width / 2, y: visible.midY - size.height / 2,
                        width: size.width, height: size.height), display: true)
        NSApp.activate()
        // 지도는 열 때마다 새로 읽는다
        contentView = NSHostingView(rootView: MapView(displays: Displays.list(), windows: Windows.list(), spaces: Spaces.list()))
        makeKeyAndOrderFront(nil)
    }
}
