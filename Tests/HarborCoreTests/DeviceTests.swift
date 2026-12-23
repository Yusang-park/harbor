import XCTest
@testable import HarborCore

final class DeviceTests: XCTestCase {
    // MARK: Screens

    func testMainScreenTypesShareOneTouchTarget() {
        XCTAssertEqual(SimulatorScreen.touchTarget(id: 7, type: 1), 1)
        XCTAssertEqual(SimulatorScreen.touchTarget(id: 7, type: 2), 1)
    }

    func testOtherScreensAreTouchedByNumber() {
        XCTAssertEqual(SimulatorScreen.touchTarget(id: 1, type: 0), 0x4000_0001)
        XCTAssertEqual(SimulatorScreen.touchTarget(id: 3, type: 0), 0x4000_0003)
    }

    func testShownScreenStaysWhileLit() {
        XCTAssertEqual(SimulatorScreen.shown(now: 0, isLit: { _ in true }, count: 2), 0)
    }

    func testBlackScreenGivesWayToTheLitOne() {
        XCTAssertEqual(SimulatorScreen.shown(now: 0, isLit: { $0 == 1 }, count: 2), 1)
        XCTAssertEqual(SimulatorScreen.shown(now: 1, isLit: { $0 == 0 }, count: 2), 0)
    }

    func testAllScreensBlackChangesNothing() {
        XCTAssertEqual(SimulatorScreen.shown(now: 1, isLit: { _ in false }, count: 2), 1)
    }

    func testOnlyScreenIsNeverLookedAt() {
        XCTAssertEqual(SimulatorScreen.shown(now: 0, isLit: { _ in XCTFail("Looked at"); return false }, count: 1), 0)
    }

    private func isLit(_ pixels: [UInt32], width: Int, height: Int) -> Bool {
        pixels.withUnsafeBytes { SimulatorScreen.isLit($0.baseAddress!, width: width, height: height, bytesPerRow: width * 4) }
    }

    func testOpaqueBlackIsNotLit() {
        XCTAssertFalse(isLit(Array(repeating: 0xFF00_0000, count: 128 * 256), width: 128, height: 256))
    }

    func testALitBandIsSeen() {
        var pixels = Array(repeating: UInt32(0xFF00_0000), count: 128 * 256)
        for index in (128 * 200)..<(128 * 220) { pixels[index] = 0xFF10_2030 }
        XCTAssertTrue(isLit(pixels, width: 128, height: 256))
    }

    func testScreenSmallerThanTheGridIsStillRead() {
        XCTAssertTrue(isLit([0xFF00_0000, 0xFF00_00FF, 0xFF00_0000, 0xFF00_0000], width: 2, height: 2))
    }

    func testTouchKnowsTheEdgeItStartsAt() {
        XCTAssertEqual(TouchEdge(at: CGPoint(x: 0.5, y: 0.99)), .bottom)
        XCTAssertEqual(TouchEdge(at: CGPoint(x: 0.5, y: 0.01)), .top)
        XCTAssertEqual(TouchEdge(at: CGPoint(x: 0.01, y: 0.5)), .left)
        XCTAssertEqual(TouchEdge(at: CGPoint(x: 0.99, y: 0.5)), .right)
        XCTAssertEqual(TouchEdge(at: CGPoint(x: 0.5, y: 0.5)), TouchEdge.none)
    }

    func testBottomEdgeWinsInACorner() {
        XCTAssertEqual(TouchEdge(at: CGPoint(x: 0, y: 1)), .bottom)
    }

    // MARK: Keys

    func testKeysGoByTheirPlace() {
        XCTAssertEqual(PhoneKey.usages[0], 0x04)
        XCTAssertEqual(PhoneKey.usages[36], 0x28)
        XCTAssertEqual(PhoneKey.usages[51], 0x2A)
        XCTAssertEqual(PhoneKey.usages[56], 0xE1)
    }

    func testNoTwoKeysShareAPlace() {
        XCTAssertEqual(Set(PhoneKey.usages.values).count, PhoneKey.usages.count)
    }

    func testModifierGoesDownThenUp() {
        var held = HeldModifiers()
        XCTAssertEqual(held.changed(56, isOn: true).map(\.isDown), [true])
        XCTAssertEqual(held.changed(56, isOn: false).map(\.isDown), [false])
    }

    func testOneShiftGoesUpWhileTheOtherIsHeld() {
        var held = HeldModifiers()
        _ = held.changed(56, isOn: true)
        _ = held.changed(60, isOn: true)
        XCTAssertEqual(held.changed(56, isOn: true).map(\.isDown), [false])
        XCTAssertEqual(held.releaseAll(), [60])
    }

    func testModifierPressedElsewhereIsNotLetGoHere() {
        var held = HeldModifiers()
        XCTAssertTrue(held.changed(55, isOn: false).isEmpty)
    }

    func testCapsLockIsAWholePress() {
        var held = HeldModifiers()
        XCTAssertEqual(held.changed(PhoneKey.capsLock, isOn: true).map(\.isDown), [true, false])
        XCTAssertTrue(held.releaseAll().isEmpty)
    }

    // MARK: Scrolling

    private let middle = CGPoint(x: 0.5, y: 0.5)

    func testScrollPressesUnderThePointerThenMoves() {
        var drag = WheelDrag()
        XCTAssertEqual(drag.scroll(by: CGSize(width: 0, height: -0.25), at: middle), [.press(middle), .move(CGPoint(x: 0.5, y: 0.25))])
        XCTAssertEqual(drag.scroll(by: CGSize(width: 0, height: 0.125), at: middle), [.move(CGPoint(x: 0.5, y: 0.375))])
    }

    func testEndLiftsTheFingerWhereItIs() {
        var drag = WheelDrag()
        _ = drag.scroll(by: CGSize(width: 0, height: -0.25), at: middle)
        XCTAssertEqual(drag.end(), [.release(CGPoint(x: 0.5, y: 0.25))])
        XCTAssertFalse(drag.isPressed)
        XCTAssertEqual(drag.end(), [])
    }

    func testAtAnEdgeTheFingerLiftsAndStartsAgain() {
        var drag = WheelDrag()
        _ = drag.scroll(by: CGSize(width: 0, height: -0.375), at: middle)
        XCTAssertEqual(drag.scroll(by: CGSize(width: 0, height: -0.25), at: middle),
                       [.release(CGPoint(x: 0.5, y: 0.125)), .press(middle), .move(CGPoint(x: 0.5, y: 0.25))])
    }

    func testFingerNeverComesDownOnAnEdge() {
        var drag = WheelDrag()
        let steps = drag.scroll(by: CGSize(width: 0, height: 0.125), at: CGPoint(x: 1, y: 0))
        XCTAssertEqual(steps.first, .press(CGPoint(x: WheelDrag.room.upperBound, y: WheelDrag.room.lowerBound)))
    }

    func testScrollTooShortForADragTouchesNothing() {
        var drag = WheelDrag()
        XCTAssertEqual(drag.scroll(by: CGSize(width: 0, height: -0.0078125), at: middle), [])
        XCTAssertEqual(drag.end(), [])
        XCTAssertEqual(drag.scroll(by: CGSize(width: 0, height: -0.0078125), at: middle), [], "What came before the end does not count")
    }

    func testShortScrollsAddUpToADrag() {
        var drag = WheelDrag()
        _ = drag.scroll(by: CGSize(width: 0, height: -0.0078125), at: middle)
        XCTAssertEqual(drag.scroll(by: CGSize(width: 0, height: -0.0234375), at: middle), [.press(middle), .move(CGPoint(x: 0.5, y: 0.46875))])
    }

    private func height(_ step: WheelDrag.Step?) -> Double? {
        if case .move(let point) = step { return point.y }
        return nil
    }

    func testAGlideSlowsDownAndEndsWhereItWasGoing() {
        var queue = TouchQueue()
        queue.glides = true
        let end = CGPoint(x: 0.5, y: 0.25)
        queue.add([.press(middle), .move(end), .release(end)])
        XCTAssertEqual(queue.next(), .press(middle))
        var heights = [0.5]
        while let height = height(queue.next()) { heights.append(height) }
        let lengths = zip(heights, heights.dropFirst()).map { $0 - $1 }
        XCTAssertGreaterThan(lengths.count, 5)
        XCTAssertEqual(lengths, lengths.sorted(by: >), "No move is longer than the one before")
        XCTAssertEqual(heights.last, 0.25)
        XCTAssertLessThanOrEqual(lengths.last!, TouchQueue.near)
        XCTAssertNil(queue.next(), "The release came after the last move")
    }

    func testAGlideTurnsToANewerEnd() {
        var queue = TouchQueue()
        queue.glides = true
        queue.add([.press(middle), .move(CGPoint(x: 0.5, y: 0.25))])
        _ = queue.next()
        let first = height(queue.next())!
        queue.add([.move(CGPoint(x: 0.5, y: 0.75))])
        XCTAssertGreaterThan(height(queue.next())!, first)
    }

    func testWithoutAGlideTheFingerIsThereAtOnce() {
        var queue = TouchQueue()
        queue.add([.press(middle), .move(CGPoint(x: 0.5, y: 0.25))])
        _ = queue.next()
        XCTAssertEqual(queue.next(), .move(CGPoint(x: 0.5, y: 0.25)))
        XCTAssertNil(queue.next())
    }

    func testWaitingMovesBecomeTheNewestOne() {
        var queue = TouchQueue()
        queue.add([.press(middle), .move(CGPoint(x: 0.5, y: 0.4))])
        queue.add([.move(CGPoint(x: 0.5, y: 0.3))])
        queue.add([.release(CGPoint(x: 0.5, y: 0.3))])
        XCTAssertEqual(queue.next(), .press(middle))
        XCTAssertEqual(queue.next(), .move(CGPoint(x: 0.5, y: 0.3)))
        XCTAssertEqual(queue.next(), .release(CGPoint(x: 0.5, y: 0.3)))
        XCTAssertNil(queue.next())
    }

    func testNoMovementTouchesNothing() {
        var drag = WheelDrag()
        XCTAssertEqual(drag.scroll(by: .zero, at: middle), [])
        XCTAssertFalse(drag.isPressed)
    }

    // MARK: Turning off

    func testNextTabIsTheRunningPhoneToTheRight() {
        XCTAssertEqual(DeviceTabs.next(after: "b", in: [("a", true), ("b", true), ("c", true)]), "c")
    }

    func testNextTabFallsBackToTheLeft() {
        XCTAssertEqual(DeviceTabs.next(after: "c", in: [("a", true), ("b", true), ("c", true)]), "b")
    }

    func testPhonesThatAreOffAreNotOpened() {
        XCTAssertEqual(DeviceTabs.next(after: "a", in: [("a", true), ("b", false), ("c", true)]), "c")
        XCTAssertNil(DeviceTabs.next(after: "a", in: [("a", true), ("b", false)]))
    }

    func testTurningOffAPhoneNoLongerListedShowsARunningOne() {
        XCTAssertEqual(DeviceTabs.next(after: "x", in: [("a", false), ("b", true)]), "b")
    }

    func testHeldKeyNeverEndsASession() {
        XCTAssertTrue(CloseKeyGuard().ignores(at: 100, isRepeat: true))
        XCTAssertFalse(CloseKeyGuard().ignores(at: 100, isRepeat: false))
    }

    func testSecondPressRightAfterTurningOffBelongsToThePhone() {
        var closing = CloseKeyGuard()
        closing.turnedOff(at: 100)
        XCTAssertTrue(closing.ignores(at: 100.4, isRepeat: false))
        XCTAssertFalse(closing.ignores(at: 101.5, isRepeat: false))
    }

    func testPressThatWaitedInLineOnABusyMacBelongsToThePhone() {
        var closing = CloseKeyGuard()
        closing.turnedOff(at: 103)
        XCTAssertTrue(closing.ignores(at: 101.5, isRepeat: false))
    }
}
