import CoreGraphics
import XCTest
@testable import WindRunnerCore

final class SnapAndHistoryTests: XCTestCase {
    private let landscape = CGRect(x: 100, y: 0, width: 1600, height: 1000)
    private let portrait = CGRect(x: 0, y: 0, width: 1000, height: 1600)

    private func zone(_ x: CGFloat, _ y: CGFloat, _ display: CGRect) -> UnitRect? {
        SnapZones.layout(at: CGPoint(x: display.minX + x * display.width, y: display.minY + y * display.height), in: display)
    }

    func testLandscapeZones() {
        XCTAssertNil(zone(0.5, 0.5, landscape))
        XCTAssertEqual(zone(0, 0.5, landscape), .leftHalf)
        XCTAssertEqual(zone(1, 0.5, landscape), .rightHalf)
        XCTAssertEqual(zone(0.5, 0, landscape), .full)
        XCTAssertEqual(zone(0, 0, landscape), .topLeft)
        XCTAssertEqual(zone(1, 1, landscape), .bottomRight)
        XCTAssertEqual(zone(0.2, 1, landscape), .columns(0, 1, of: 3))
        XCTAssertEqual(zone(0.33, 1, landscape), .columns(0, 2, of: 3))
        XCTAssertEqual(zone(0.5, 1, landscape), .columns(1, 2, of: 3))
        XCTAssertEqual(zone(0.66, 1, landscape), .columns(1, 3, of: 3))
        XCTAssertEqual(zone(0.8, 1, landscape), .columns(2, 3, of: 3))
    }

    func testPortraitZones() {
        XCTAssertEqual(zone(0, 0.2, portrait), .rows(0, 1, of: 3))
        XCTAssertEqual(zone(1, 0.5, portrait), .rows(1, 2, of: 3))
        XCTAssertEqual(zone(0.3, 1, portrait), .leftHalf)
        XCTAssertEqual(zone(0, 1, portrait), .bottomLeft)
    }

    func testPointerOutsideDisplay() {
        XCTAssertNil(SnapZones.layout(at: CGPoint(x: 0, y: 500), in: landscape))
    }

    func testHistoryKeepsFirstOriginalUntilUserMovesWindow() {
        let a = CGRect(x: 0, y: 0, width: 300, height: 200), b = a.offsetBy(dx: 100, dy: 0), c = a.offsetBy(dx: 200, dy: 0)
        var history = RestoreHistory()
        history.record(window: 1, before: a, after: b)
        history.record(window: 1, before: b, after: c)
        XCTAssertEqual(history.original(for: 1), a)
        let dragged = a.offsetBy(dx: 50, dy: 50)
        history.record(window: 1, before: dragged, after: b)
        XCTAssertEqual(history.original(for: 1), dragged)
        history.forget(window: 1)
        XCTAssertNil(history.original(for: 1))
    }

    func testHistoryIsBounded() {
        var history = RestoreHistory(capacity: 2)
        for id in 1...3 { history.record(window: UInt32(id), before: .zero, after: landscape) }
        XCTAssertNil(history.original(for: 1))
        XCTAssertNotNil(history.original(for: 3))
    }

    func testHelperShortcut() throws {
        XCTAssertEqual(HelperShortcut.input(for: CGRect(x: -5, y: 33, width: 756, height: 949)),
                       #"{"x":-5,"y":33,"w":756,"h":949}"#)
        let plist = try PropertyListSerialization.propertyList(from: HelperShortcut.workflowData(), format: nil)
        let actions = try XCTUnwrap((plist as? [String: Any])?["WFWorkflowActions"] as? [[String: Any]])
        XCTAssertEqual(actions.compactMap { $0["WFWorkflowActionIdentifier"] as? String }, [
            "is.workflow.actions.detect.dictionary", "is.workflow.actions.filter.windows",
            "is.workflow.actions.movewindow", "is.workflow.actions.resizewindow",
        ])
    }
}
