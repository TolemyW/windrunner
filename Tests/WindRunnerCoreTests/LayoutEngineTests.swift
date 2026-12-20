import CoreGraphics
import XCTest
@testable import WindRunnerCore

final class LayoutEngineTests: XCTestCase {
    private let laptop = CGRect(x: 0, y: 33, width: 1512, height: 949)
    private let external = CGRect(x: 1512, y: 0, width: 1920, height: 1080)
    private var engine: LayoutEngine { LayoutEngine(displays: [external, laptop]) }

    func testTilesWithinCurrentDisplay() {
        let window = CGRect(x: 1700, y: 100, width: 800, height: 600)
        XCTAssertEqual(engine.target(for: .tile(.leftHalf), window: window), CGRect(x: 1512, y: 0, width: 960, height: 1080))
        XCTAssertEqual(engine.target(for: .tile(.full), window: window), external)
    }

    func testRepeatedLeftWalksAcrossDisplaysAndStops() {
        var window = CGRect(x: 1700, y: 100, width: 800, height: 600)
        var steps: [CGRect] = []
        for _ in 0..<4 {
            window = engine.target(for: .tile(.leftHalf), side: .left, window: window)!
            steps.append(window)
        }
        XCTAssertEqual(steps, [
            CGRect(x: 1512, y: 0, width: 960, height: 1080),
            CGRect(x: 756, y: 33, width: 756, height: 949),
            CGRect(x: 0, y: 33, width: 756, height: 949),
            CGRect(x: 0, y: 33, width: 756, height: 949),
        ])
    }

    func testRepeatedRightAcceptsMenuBarOffsetAndWideWindows() {
        // Shifted down and shortened by a menu bar, as macOS does on displays that auto-hide it.
        let shifted = CGRect(x: 1512, y: 30, width: 960, height: 1050)
        XCTAssertEqual(engine.target(for: .tile(.leftHalf), side: .left, window: shifted), CGRect(x: 756, y: 33, width: 756, height: 949))
        // An app that cannot get as narrow as half the display.
        let wide = CGRect(x: 612, y: 33, width: 900, height: 949)
        XCTAssertEqual(engine.target(for: .tile(.rightHalf), side: .right, window: wide), CGRect(x: 1512, y: 0, width: 960, height: 1080))
    }

    func testRepeatCanBeDisabled() {
        var engine = engine
        engine.repeatAcrossDisplays = false
        let half = CGRect(x: 1512, y: 0, width: 960, height: 1080)
        XCTAssertEqual(engine.target(for: .tile(.leftHalf), side: .left, window: half), half)
    }

    func testRepeatWorksWithAdjustedSizes() {
        let wide = UnitRect(x: 0, y: 0, width: 0.8, height: 1)
        let placed = engine.frame(for: wide, in: external)
        XCTAssertEqual(engine.target(for: .tile(wide), side: .left, window: placed),
                       engine.frame(for: UnitRect(x: 0.2, y: 0, width: 0.8, height: 1), in: laptop))
    }

    func testOnlyLeftAndRightContinue() {
        let third = engine.frame(for: .columns(0, 1, of: 3), in: external)
        XCTAssertEqual(engine.target(for: .tile(.columns(0, 1, of: 3)), window: third), third)
        XCTAssertEqual(WindowCommand.defaults.filter { $0.side != nil }.map(\.id), ["left", "right"])
    }

    func testRepeatWorksWithMargins() {
        let engine = LayoutEngine(displays: [laptop, external], margin: 20)
        let half = engine.frame(for: .leftHalf, in: external)
        XCTAssertEqual(engine.target(for: .tile(.leftHalf), side: .left, window: half), engine.frame(for: .rightHalf, in: laptop))
    }

    func testMovingBetweenDisplaysKeepsLayoutAndWraps() {
        for margin in [0.0, 10, 30] {
            for tight in [false, true] {
                let engine = LayoutEngine(displays: [laptop, external], margin: margin, tightEdges: tight)
                for unit in [UnitRect.full, .leftHalf, .rightHalf, .topRight, .columns(1, 2, of: 3)] {
                    let start = engine.frame(for: unit, in: external)
                    let moved = engine.target(for: .moveToDisplay(offset: 1), window: start)!
                    let wanted = engine.frame(for: unit, in: laptop)
                    XCTAssertTrue(moved.isClose(to: wanted, tolerance: 1), "\(unit) margin \(margin): \(moved) != \(wanted)")
                    let back = engine.target(for: .moveToDisplay(offset: -1), window: moved)!
                    XCTAssertTrue(back.isClose(to: start, tolerance: 2), "\(unit) margin \(margin): \(back) != \(start)")
                }
            }
        }
    }

    func testMovingNeedsASecondDisplay() {
        let engine = LayoutEngine(displays: [laptop])
        XCTAssertNil(engine.target(for: .moveToDisplay(offset: 1), window: laptop))
    }

    func testMargins() {
        let area = CGRect(x: 0, y: 0, width: 1000, height: 800)
        var engine = LayoutEngine(displays: [area], margin: 10)
        XCTAssertEqual(engine.frame(for: .leftHalf, in: area), CGRect(x: 10, y: 10, width: 485, height: 780))
        XCTAssertEqual(engine.frame(for: .rightHalf, in: area), CGRect(x: 505, y: 10, width: 485, height: 780))
        engine.tightEdges = true
        XCTAssertEqual(engine.frame(for: .leftHalf, in: area), CGRect(x: 0, y: 0, width: 495, height: 800))
    }

    func testCenterKeepsSizeAndFitsDisplay() {
        XCTAssertEqual(engine.target(for: .center, window: CGRect(x: 10, y: 50, width: 400, height: 301)),
                       CGRect(x: 556, y: 357, width: 400, height: 301))
        let oversized = engine.target(for: .center, window: CGRect(x: 0, y: 0, width: 1500, height: 3000))!
        XCTAssertEqual(oversized.height, 949)
    }

    func testOffScreenWindowUsesNearestDisplay() {
        XCTAssertEqual(engine.displayIndex(for: CGRect(x: 5000, y: 0, width: 100, height: 100)), 1)
        XCTAssertNil(LayoutEngine(displays: []).displayIndex(for: .zero))
    }

    func testRestoreUsesOriginalFrame() {
        let original = CGRect(x: 5, y: 60, width: 500, height: 400)
        XCTAssertEqual(engine.target(for: .restore, window: laptop, original: original), original)
        XCTAssertNil(engine.target(for: .restore, window: laptop))
    }

    func testTooWideWindowKeepsToTheDisplayEdge() {
        // The laptop's right half is x 756...1512. An app that cannot get narrower than 900 points
        // must end at the right edge, not start in the middle and run off the display.
        let right = engine.frame(for: .rightHalf, in: laptop)
        XCTAssertEqual(engine.fitted(CGRect(x: 756, y: 33, width: 900, height: 949), to: right),
                       CGRect(x: 612, y: 33, width: 900, height: 949))
        // The left half already starts at the edge.
        XCTAssertNil(engine.fitted(CGRect(x: 0, y: 33, width: 900, height: 949), to: engine.frame(for: .leftHalf, in: laptop)))
        // A window that fits, or is smaller, stays.
        XCTAssertNil(engine.fitted(right, to: right))
        XCTAssertNil(engine.fitted(CGRect(x: 756, y: 33, width: 700, height: 900), to: right))
    }

    func testTooLargeWindowKeepsToTheCornerAndMargins() {
        var engine = engine
        engine.margin = 10
        // Bottom right corner, with a minimum size larger than the quarter.
        let corner = engine.frame(for: .bottomRight, in: laptop)
        let fitted = engine.fitted(CGRect(origin: corner.origin, size: CGSize(width: 900, height: 600)), to: corner)
        XCTAssertEqual(fitted?.maxX, corner.maxX)
        XCTAssertEqual(fitted?.maxY, corner.maxY)
        // A middle column grows equally to both sides.
        let middle = engine.frame(for: UnitRect(x: 1.0 / 3, y: 0, width: 1.0 / 3, height: 1), in: laptop)
        let wide = engine.fitted(CGRect(origin: middle.origin, size: CGSize(width: 800, height: middle.height)), to: middle)
        XCTAssertEqual(wide?.midX ?? 0, middle.midX, accuracy: 1)
        // Wider than the display: it starts at the left edge.
        XCTAssertEqual(engine.fitted(CGRect(x: 756, y: 33, width: 1600, height: 949), to: engine.frame(for: .rightHalf, in: laptop))?.minX, 0)
    }

    func testPlacesAKnownLargerSizeInOneMove() {
        let right = engine.frame(for: .rightHalf, in: laptop)
        XCTAssertEqual(engine.placed(right, size: CGSize(width: 900, height: 949)), CGRect(x: 612, y: 33, width: 900, height: 949))
        XCTAssertEqual(engine.placed(right, size: right.size), right)
        // Smaller, as when the display the window came from limits it: it starts at the target.
        XCTAssertEqual(engine.placed(right, size: CGSize(width: 600, height: 900)).origin, right.origin)
    }

    func testMinimumSizesAreLearnedAndCorrected() {
        var sizes = MinimumSizes()
        let half = CGSize(width: 756, height: 949)
        XCTAssertEqual(sizes.size(for: 7, wanted: half), half)
        sizes.record(window: 7, wanted: half, actual: CGSize(width: 900, height: 949))
        XCTAssertEqual(sizes.size(for: 7, wanted: half), CGSize(width: 900, height: 949))
        XCTAssertEqual(sizes.size(for: 7, wanted: CGSize(width: 1512, height: 949)), CGSize(width: 1512, height: 949))
        XCTAssertEqual(sizes.size(for: 8, wanted: half), half)
        // Asked for the known minimum and got it: nothing changes.
        sizes.record(window: 7, wanted: CGSize(width: 900, height: 949), actual: CGSize(width: 900, height: 949))
        XCTAssertEqual(sizes.size(for: 7, wanted: half).width, 900)
        // The window became narrower than the known minimum, so that was wrong.
        sizes.record(window: 7, wanted: CGSize(width: 500, height: 949), actual: CGSize(width: 500, height: 949))
        XCTAssertEqual(sizes.size(for: 7, wanted: half), half)
    }
}
