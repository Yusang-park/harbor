import HarborCore
import XCTest

final class TabDropSpotTests: XCTestCase {
    private let tabs = [(id: "a", minX: 0.0, maxX: 100.0), (id: "b", minX: 100.0, maxX: 200.0)]

    func testTheMiddleOfATabTakesASession() {
        XCTAssertEqual(TabDropSpot.at(150, in: tabs, intoTabs: true), .tab("b"))
    }

    func testTheEdgesOfATabAreTheGapsBesideIt() {
        XCTAssertEqual(TabDropSpot.at(110, in: tabs, intoTabs: true), .gap(1))
        XCTAssertEqual(TabDropSpot.at(90, in: tabs, intoTabs: true), .gap(1))
        XCTAssertEqual(TabDropSpot.at(5, in: tabs, intoTabs: true), .gap(0))
    }

    func testATabGoesIntoTheNearestGap() {
        XCTAssertEqual(TabDropSpot.at(40, in: tabs, intoTabs: false), .gap(0))
        XCTAssertEqual(TabDropSpot.at(160, in: tabs, intoTabs: false), .gap(2))
    }

    func testPastTheLastTabIsTheLastGap() {
        XCTAssertEqual(TabDropSpot.at(500, in: tabs, intoTabs: true), .gap(2))
    }
}
