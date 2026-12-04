import CoreGraphics
import Testing
@testable import PaneAtlas

/// 타일링 격자 계산
struct TilingTests {
    @Test func 창_다섯_개는_3열_2행에_위에서부터_채운다() {
        let visible = CGRect(x: 0, y: 25, width: 3000, height: 2000)
        let frames = Geometry.tilingFrames(count: 5, visible: visible)
        #expect(frames.count == 5)
        #expect(frames[0] == CGRect(x: 0, y: 25, width: 1000, height: 1000))
        #expect(frames[2] == CGRect(x: 2000, y: 25, width: 1000, height: 1000))
        #expect(frames[3] == CGRect(x: 0, y: 1025, width: 1000, height: 1000))
    }
}
