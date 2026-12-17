import XCTest
@testable import WindRunnerCore

final class AppVersionTests: XCTestCase {
    func testParsing() {
        XCTAssertEqual(AppVersion("v0.1.0")?.description, "0.1.0")
        XCTAssertEqual(AppVersion("12.3.45")?.description, "12.3.45")
        for text in ["", "v", "1.2", "1.2.3.4", "1..3", "1.2.x", "1.2.-3", "development", "v1.0.0-beta"] {
            XCTAssertNil(AppVersion(text), text)
        }
    }

    func testOrderIsNumeric() throws {
        XCTAssertLessThan(try XCTUnwrap(AppVersion("0.9.0")), try XCTUnwrap(AppVersion("0.10.0")))
        XCTAssertLessThan(try XCTUnwrap(AppVersion("0.10.9")), try XCTUnwrap(AppVersion("1.0.0")))
    }

    func testNewestRelease() {
        let feed = #"""
        <feed xmlns="http://www.w3.org/2005/Atom">
          <link type="text/html" rel="alternate" href="https://github.com/TolemyW/windrunner/releases"/>
          <entry>
            <link rel="alternate" type="text/html" href="https://github.com/TolemyW/windrunner/releases/tag/v0.2.0"/>
            <content type="html">&lt;a href="https://github.com/TolemyW/windrunner/releases/tag/v9.0.0"&gt;</content>
          </entry>
          <entry><link rel="alternate" type="text/html" href="https://github.com/TolemyW/windrunner/releases/tag/v0.10.0"/></entry>
          <entry><link rel="alternate" type="text/html" href="https://github.com/TolemyW/windrunner/releases/tag/nightly"/></entry>
        </feed>
        """#
        XCTAssertEqual(AppVersion.newest(inFeed: feed), AppVersion("0.10.0"))
        XCTAssertNil(AppVersion.newest(inFeed: "<feed></feed>"))
    }
}
