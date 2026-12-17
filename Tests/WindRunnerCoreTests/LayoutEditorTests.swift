import CoreGraphics
import XCTest
@testable import WindRunnerCore

final class LayoutEditorTests: XCTestCase {
    private let size = CGSize(width: 480, height: 240) // 20 points per grid cell

    private func drag(_ unit: UnitRect, from: CGPoint, to: CGPoint) -> UnitRect {
        LayoutEditor(unit: unit, start: from, in: size).unit(draggedTo: to)
    }

    private func assertEqual(_ a: UnitRect, _ b: UnitRect, line: UInt = #line) {
        for (x, y) in [(a.x, b.x), (a.y, b.y), (a.width, b.width), (a.height, b.height)] {
            XCTAssertEqual(x, y, accuracy: 0.0001, "\(a) != \(b)", line: line)
        }
    }

    func testParts() {
        func part(_ x: CGFloat, _ y: CGFloat) -> LayoutEditor.Part { LayoutEditor.part(at: CGPoint(x: x, y: y), of: .leftHalf, in: size) }
        XCTAssertEqual(part(240, 120), .edges(horizontal: 1, vertical: 0))
        XCTAssertEqual(part(238, 238), .edges(horizontal: 1, vertical: 1))
        XCTAssertEqual(part(100, 2), .edges(horizontal: 0, vertical: -1))
        XCTAssertEqual(part(100, 100), .inside)
        XCTAssertEqual(part(400, 100), .outside)
    }

    func testDraggingAnEdgeResizesAndSnaps() {
        assertEqual(drag(.leftHalf, from: CGPoint(x: 240, y: 120), to: CGPoint(x: 323, y: 10)), .columns(0, 2, of: 3))
        assertEqual(drag(.rightHalf, from: CGPoint(x: 240, y: 120), to: CGPoint(x: 160, y: 120)), .columns(1, 3, of: 3))
    }

    func testDraggingACornerResizesBothWays() {
        assertEqual(drag(.leftHalf, from: CGPoint(x: 240, y: 240), to: CGPoint(x: 360, y: 120)),
                    UnitRect(x: 0, y: 0, width: 0.75, height: 0.5))
    }

    func testEdgesCannotCrossOrLeaveTheDisplay() {
        assertEqual(drag(.leftHalf, from: CGPoint(x: 240, y: 120), to: CGPoint(x: -50, y: 120)), .columns(0, 1, of: 24))
        assertEqual(drag(.leftHalf, from: CGPoint(x: 240, y: 120), to: CGPoint(x: 900, y: 120)), .full)
    }

    func testDraggingInsideMovesWithinTheDisplay() {
        assertEqual(drag(.leftHalf, from: CGPoint(x: 100, y: 120), to: CGPoint(x: 221, y: 120)), .columns(1, 3, of: 4))
        assertEqual(drag(.leftHalf, from: CGPoint(x: 100, y: 120), to: CGPoint(x: 900, y: 120)), .rightHalf)
        let offGrid = UnitRect(x: 0.11, y: 0.13, width: 0.5, height: 0.5)
        assertEqual(drag(offGrid, from: CGPoint(x: 150, y: 90), to: CGPoint(x: 152, y: 91)), offGrid)
    }

    func testDraggingOutsideDrawsANewArea() {
        assertEqual(drag(.topLeft, from: CGPoint(x: 310, y: 150), to: CGPoint(x: 470, y: 230)),
                    UnitRect(x: 15.0 / 24, y: 7.0 / 12, width: 9.0 / 24, height: 5.0 / 12))
    }

    func testTypedValuesStayOnTheDisplay() {
        var unit = UnitRect.rightHalf
        unit.setWidth(0.7)
        assertEqual(unit, UnitRect(x: 0.3, y: 0, width: 0.7, height: 1))
        unit.setX(0.9)
        XCTAssertEqual(unit.x, 0.3, accuracy: 0.0001)
        unit.setHeight(0)
        XCTAssertEqual(unit.height, UnitRect.minimumLength)
        unit.setY(2)
        XCTAssertEqual(unit.maxY, 1, accuracy: 0.0001)
    }
}
