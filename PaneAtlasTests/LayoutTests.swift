import CoreGraphics
import Foundation
import Testing
@testable import PaneAtlas

/// 레이아웃의 창 매칭
struct LayoutTests {
    let frame = CGRect(x: 0, y: 0, width: 800, height: 600)

    func entry(_ bundleID: String, _ title: String, on display: String = "A", space: Int? = nil) -> Layout.Entry {
        Layout.Entry(bundleID: bundleID, title: title, displayUUID: display, spaceIndex: space, frame: frame)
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

    @Test func 없는_데스크탑의_항목은_건너뛴다() {
        let entries = [entry("vivaldi", "메일", on: "A", space: 3),
                       entry("fork", "repo", on: "A", space: 1)]
        let windows = [LayoutCandidate(id: 1, bundleID: "vivaldi", title: "메일", displayUUID: "A", spaceIndex: 1),
                       LayoutCandidate(id: 2, bundleID: "fork", title: "repo", displayUUID: "A", spaceIndex: 1)]
        let available: Set<SpaceLocation> = [SpaceLocation(displayUUID: "A", spaceIndex: 1),
                                             SpaceLocation(displayUUID: "A", spaceIndex: 2)]
        let result = LayoutMatcher.match(entries, to: windows, displays: ["A"], availableSpaces: available)
        #expect(result.map(\.entry) == [1])
        #expect(result.map(\.window) == [2])
    }

    @Test func 같은_Space_창을_우선_매칭하고_없으면_다른_Space_창과_짝짓는다() {
        let sameTitleEntries = [entry("vivaldi", "문서", on: "A", space: 1),
                                entry("vivaldi", "문서", on: "A", space: 2)]
        let sameTitleWindows = [
            LayoutCandidate(id: 10, bundleID: "vivaldi", title: "문서", displayUUID: "A", spaceIndex: 2),
            LayoutCandidate(id: 11, bundleID: "vivaldi", title: "문서", displayUUID: "A", spaceIndex: 1),
        ]
        let available: Set<SpaceLocation> = [SpaceLocation(displayUUID: "A", spaceIndex: 1),
                                             SpaceLocation(displayUUID: "A", spaceIndex: 2)]
        let matchedSame = LayoutMatcher.match(sameTitleEntries, to: sameTitleWindows, displays: ["A"], availableSpaces: available)
        #expect(matchedSame.contains { $0.entry == 0 && $0.window == 11 })
        #expect(matchedSame.contains { $0.entry == 1 && $0.window == 10 })

        let changedTitleEntries = [entry("vivaldi", "이전 제목", on: "A", space: 1),
                                   entry("fork", "repo", on: "A", space: 1)]
        let crossSpaceWindows = [
            LayoutCandidate(id: 20, bundleID: "vivaldi", title: "새 제목", displayUUID: "A", spaceIndex: 2),
            LayoutCandidate(id: 21, bundleID: "vivaldi", title: "새 제목", displayUUID: "A", spaceIndex: 1),
            LayoutCandidate(id: 22, bundleID: "fork", title: "repo", displayUUID: "A", spaceIndex: 2),
        ]
        let matchedCross = LayoutMatcher.match(changedTitleEntries, to: crossSpaceWindows, displays: ["A"], availableSpaces: available)
        #expect(matchedCross.contains { $0.entry == 0 && $0.window == 21 })
        #expect(matchedCross.contains { $0.entry == 1 && $0.window == 22 })
    }

    @Test func spaceIndex가_없는_예전_레이아웃을_디코딩하고_매칭한다() throws {
        let json = """
        {
          "name": "legacy",
          "entries": [
            {
              "bundleID": "vivaldi",
              "title": "메일",
              "displayUUID": "A",
              "frame": [[0, 0], [800, 600]]
            },
            {
              "bundleID": "fork",
              "title": "repo",
              "displayUUID": "A",
              "spaceIndex": 2,
              "frame": [[0, 0], [800, 600]]
            }
          ]
        }
        """
        let layout = try JSONDecoder().decode(Layout.self, from: Data(json.utf8))
        #expect(layout.entries[0].spaceIndex == nil)
        #expect(layout.entries[1].spaceIndex == 2)

        let windows = [LayoutCandidate(id: 1, bundleID: "vivaldi", title: "메일"),
                       LayoutCandidate(id: 2, bundleID: "fork", title: "repo")]
        let result = LayoutMatcher.match(layout.entries, to: windows, displays: ["A"])
        #expect(result.map(\.entry) == [0, 1])
        #expect(result.map(\.window) == [1, 2])
    }

    @Test func 단축키_활성화_여부에_따라_전환_가능한_Space를_판별한다() {
        let hotkeys: [String: Any] = [
            "118": ["enabled": true],
            "119": ["enabled": false],
            "120": ["enabled": true],
        ]
        #expect(Spaces.enabledDesktopNumbers(from: hotkeys) == [1, 3])

        let enabled: Set<Int> = [1, 3, 4, 6, 7]
        let spaces = [
            // 모니터 A: 시작 Space(2)는 단축키가 꺼져 있어도 포함, 비활성 Space(1·3)는 복귀 불가라 제외, 전체 화면 제외
            Spaces.Space(id: 1, displayUUID: "A", isCurrent: false, isFullScreen: false, fullScreenPID: nil, desktopNumber: 1, spaceIndex: 1),
            Spaces.Space(id: 2, displayUUID: "A", isCurrent: true, isFullScreen: false, fullScreenPID: nil, desktopNumber: 2, spaceIndex: 2),
            Spaces.Space(id: 3, displayUUID: "A", isCurrent: false, isFullScreen: false, fullScreenPID: nil, desktopNumber: 3, spaceIndex: 3),
            Spaces.Space(id: 4, displayUUID: "A", isCurrent: false, isFullScreen: true, fullScreenPID: 99, desktopNumber: nil, spaceIndex: nil),
            // 모니터 B: 시작 Space(4)가 복귀 가능하고, 비활성 일반 Space 중 단축키 켜진 6번만 포함 (5·10번 제외)
            Spaces.Space(id: 5, displayUUID: "B", isCurrent: true, isFullScreen: false, fullScreenPID: nil, desktopNumber: 4, spaceIndex: 1),
            Spaces.Space(id: 6, displayUUID: "B", isCurrent: false, isFullScreen: false, fullScreenPID: nil, desktopNumber: 5, spaceIndex: 2),
            Spaces.Space(id: 7, displayUUID: "B", isCurrent: false, isFullScreen: false, fullScreenPID: nil, desktopNumber: 6, spaceIndex: 3),
            Spaces.Space(id: 8, displayUUID: "B", isCurrent: false, isFullScreen: false, fullScreenPID: nil, desktopNumber: 10, spaceIndex: 4),
            // 모니터 C: 시작 Space가 전체 화면이면 비활성 일반 Space(7)도 복귀 불가라 제외
            Spaces.Space(id: 9, displayUUID: "C", isCurrent: true, isFullScreen: true, fullScreenPID: 101, desktopNumber: nil, spaceIndex: nil),
            Spaces.Space(id: 10, displayUUID: "C", isCurrent: false, isFullScreen: false, fullScreenPID: nil, desktopNumber: 7, spaceIndex: 1),
        ]
        let accessible = Spaces.accessibleSpaces(in: spaces, enabledDesktops: enabled)
        #expect(accessible.locations == [
            SpaceLocation(displayUUID: "A", spaceIndex: 2),
            SpaceLocation(displayUUID: "B", spaceIndex: 1),
            SpaceLocation(displayUUID: "B", spaceIndex: 3),
        ])
        #expect(accessible.switchableInactive.map(\.id) == [7])
    }
}
