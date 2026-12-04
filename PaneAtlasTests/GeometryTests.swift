import CoreGraphics
import Testing
@testable import PaneAtlas

/// 이 Mac의 배치: 내장(주 모니터) 2048×1326, 왼쪽에 가로 3280U, 그 왼쪽에 세로 3280U(270°), 아래에 ZEUSLAP
struct GeometryTests {
    let primaryHeight: CGFloat = 1326

    @Test func 주_모니터가_아닌_세로_모니터를_왼쪽_위_원점으로_바꾼다() {
        let vertical = CGRect(x: -6000, y: -1110, width: 2160, height: 3840)   // NSScreen 좌표
        #expect(Geometry.flip(vertical, primaryHeight: primaryHeight) == CGRect(x: -6000, y: -1404, width: 2160, height: 3840))
    }

    @Test func 두_번_바꾸면_원래대로() {
        let below = CGRect(x: -2560, y: -1600, width: 2560, height: 1600)
        #expect(Geometry.flip(Geometry.flip(below, primaryHeight: primaryHeight), primaryHeight: primaryHeight) == below)
    }

    @Test func 모든_모니터를_비율대로_가운데_맞춘다() {
        let screens = [
            CGRect(x: 0, y: 0, width: 2048, height: 1326),            // 내장
            CGRect(x: -3840, y: -834, width: 3840, height: 2160),     // 가로 3280U
            CGRect(x: -6000, y: -1404, width: 2160, height: 3840),    // 세로 3280U
            CGRect(x: -2560, y: 1326, width: 2560, height: 1600),     // ZEUSLAP
        ]
        let transform = MapTransform(screens: screens, in: CGSize(width: 1000, height: 500), padding: 20)
        // 합친 영역 8048×4330은 세로가 먼저 닿는다: (500 - 40) / 4330
        #expect(transform.bounds == CGRect(x: -6000, y: -1404, width: 8048, height: 4330))
        let mapped = transform.map(transform.bounds)
        #expect(abs(mapped.height - 460) < 0.001)
        #expect(abs(mapped.minY - 20) < 0.001)
        #expect(abs(mapped.midX - 500) < 0.001)
        // 세로 모니터는 지도에서도 세로로 길다
        let vertical = transform.map(screens[2])
        #expect(vertical.height > vertical.width)
        #expect(abs(vertical.minX - mapped.minX) < 0.001)
    }
}

/// 반 화면·전체 프레임 계산
struct DropFrameTests {
    // 세로 3280U(주 모니터 아님)의 visibleFrame, 전역 왼쪽 위 원점
    let vertical = CGRect(x: -6000, y: -1374, width: 2160, height: 3810)
    // ZEUSLAP(주 모니터 아래)
    let below = CGRect(x: -2560, y: 1326, width: 2560, height: 1570)
    let window = CGRect(x: -5000, y: 0, width: 800, height: 600)

    @Test func 세로_모니터의_왼쪽_오른쪽_반() {
        #expect(Geometry.dropFrame(zone: .left, window: window, visible: vertical) == CGRect(x: -6000, y: -1374, width: 1080, height: 3810))
        #expect(Geometry.dropFrame(zone: .right, window: window, visible: vertical) == CGRect(x: -4920, y: -1374, width: 1080, height: 3810))
    }

    @Test func 위쪽은_전체() {
        #expect(Geometry.dropFrame(zone: .top, window: window, visible: below) == below)
    }
}

/// 1/3·2/3·1/4와 격자 칸 계산
struct SnapTests {
    // 세로 3280U(주 모니터 아님)의 visibleFrame, 전역 왼쪽 위 원점
    let vertical = CGRect(x: -6000, y: -1374, width: 2160, height: 3810)
    let window = CGRect(x: -5000, y: 0, width: 800, height: 600)

    @Test func 좌우_띠의_1_3과_2_3() {
        #expect(Geometry.dropFrame(zone: .left, sideFraction: 1 / 3, window: window, visible: vertical) == CGRect(x: -6000, y: -1374, width: 720, height: 3810))
        #expect(Geometry.dropFrame(zone: .right, sideFraction: 2 / 3, window: window, visible: vertical) == CGRect(x: -5280, y: -1374, width: 1440, height: 3810))
    }

    @Test func 모서리는_1_4() {
        #expect(Geometry.dropFrame(zone: .bottomRight, window: window, visible: vertical) == CGRect(x: -4920, y: 531, width: 1080, height: 1905))
    }

    @Test func 세로_모니터_1x3_격자의_가운데_칸() {
        let monitor = CGRect(x: 0, y: 0, width: 54, height: 96)   // 지도에 그린 세로 모니터
        let cell = Geometry.gridCell(at: CGPoint(x: 27, y: 48), in: monitor, columns: 1, rows: 3, visible: vertical)
        #expect(cell == CGRect(x: -6000, y: -104, width: 2160, height: 1270))
    }
}
