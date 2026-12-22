import XCTest
@testable import HarborCore

final class SidebarSizeTests: XCTestCase {
    func testWidthStaysWithinItsBounds() {
        XCTAssertEqual(SidebarSize.clamp(100), SidebarSize.narrowest)
        XCTAssertEqual(SidebarSize.clamp(5000), SidebarSize.widest)
        XCTAssertEqual(SidebarSize.clamp(400), 400)
    }
}
