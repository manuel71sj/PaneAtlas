import Foundation
import Testing
@testable import PaneAtlas

/// URL 해석
struct URLCommandTests {
    @Test func 세_명령을_해석한다() {
        #expect(URLCommand.parse(URL(string: "paneatlas://open")!) == .openMap)
        #expect(URLCommand.parse(URL(string: "paneatlas://layout/apply?name=desk-4")!) == .applyLayout("desk-4"))
        #expect(URLCommand.parse(URL(string: "paneatlas://workspace/switch?name=%EC%BD%94%EB%94%A9")!) == .switchWorkspace("코딩"))
        #expect(URLCommand.parse(URL(string: "paneatlas://tile?display=current")!) == .tile)
    }

    @Test func 이름이_없거나_모르는_명령은_nil() {
        #expect(URLCommand.parse(URL(string: "paneatlas://layout/apply")!) == nil)
        #expect(URLCommand.parse(URL(string: "paneatlas://unknown")!) == nil)
        #expect(URLCommand.parse(URL(string: "https://open")!) == nil)
    }
}
