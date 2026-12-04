import CoreGraphics
import Testing
@testable import PaneAtlas

/// 레이아웃의 창 매칭
struct LayoutTests {
    let frame = CGRect(x: 0, y: 0, width: 800, height: 600)

    func entry(_ bundleID: String, _ title: String, on display: String = "A") -> Layout.Entry {
        Layout.Entry(bundleID: bundleID, title: title, displayUUID: display, frame: frame)
    }

    @Test func 같은_앱_창이_여러_개면_제목으로_짝짓는다() {
        let entries = [entry("vivaldi", "메일"), entry("vivaldi", "문서")]
        let windows = [LayoutCandidate(id: 1, bundleID: "vivaldi", title: "문서"),
                       LayoutCandidate(id: 2, bundleID: "vivaldi", title: "메일")]
        let result = LayoutMatcher.match(entries, to: windows, displays: ["A"])
        #expect(result.map(\.entry) == [0, 1])
        #expect(result.map(\.window) == [2, 1])
    }

    @Test func 제목이_바뀐_창은_같은_앱_안에서_순서대로() {
        let entries = [entry("vivaldi", "메일"), entry("fork", "repo")]
        let windows = [LayoutCandidate(id: 7, bundleID: "fork", title: "repo"),
                       LayoutCandidate(id: 8, bundleID: "vivaldi", title: "받은편지함 (3)")]
        let result = LayoutMatcher.match(entries, to: windows, displays: ["A"])
        #expect(result.contains { $0.entry == 1 && $0.window == 7 })
        #expect(result.contains { $0.entry == 0 && $0.window == 8 })
    }

    @Test func 사라진_모니터의_항목은_건너뛴다() {
        let entries = [entry("vivaldi", "메일", on: "B"), entry("fork", "repo", on: "A")]
        let windows = [LayoutCandidate(id: 1, bundleID: "vivaldi", title: "메일"),
                       LayoutCandidate(id: 2, bundleID: "fork", title: "repo")]
        let result = LayoutMatcher.match(entries, to: windows, displays: ["A"])
        #expect(result.map(\.entry) == [1])
    }
}
