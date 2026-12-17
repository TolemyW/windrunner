import XCTest
@testable import WindRunnerCore

final class SettingsTests: XCTestCase {
    func testDefaultCommandsAreConsistent() {
        let commands = WindowCommand.defaults
        XCTAssertEqual(Set(commands.map(\.id)).count, commands.count)
        let hotkeys = commands.compactMap(\.hotkey)
        XCTAssertEqual(Set(hotkeys).count, hotkeys.count)
        XCTAssertTrue(hotkeys.allSatisfy(\.isValid))
    }

    func testRoundTrip() throws {
        var settings = Settings()
        settings.mode = .accessibility
        settings.margin = 12
        settings.ignoredApps = ["com.example.app"]
        settings.commands[0].hotkey = nil
        settings.commands.append(.custom(id: "a", name: "Wide", rect: .topHalf))
        let decoded = try JSONDecoder().decode(Settings.self, from: JSONEncoder().encode(settings))
        XCTAssertEqual(decoded, settings)
    }

    func testMissingKeysFallBackToDefaults() throws {
        XCTAssertEqual(try JSONDecoder().decode(Settings.self, from: Data("{}".utf8)), Settings())
    }

    func testNormalizeRestoresBuiltInsAndKeepsUserChoices() throws {
        var settings = Settings()
        settings.commands = [
            WindowCommand(id: "right", name: "Old name", action: .center, hotkey: nil, showInMenu: false, group: 9),
            .custom(id: "a", name: "Mine", rect: .topHalf),
        ]
        settings.margin = 9999
        settings.normalize()
        let right = try XCTUnwrap(settings.commands.first { $0.id == "right" })
        XCTAssertEqual(right.name, "Right")
        XCTAssertEqual(right.action, .tile(.rightHalf))
        XCTAssertNil(right.hotkey)
        XCTAssertFalse(right.showInMenu)
        XCTAssertEqual(settings.commands.count, WindowCommand.defaults.count + 1)
        XCTAssertEqual(settings.commands.last?.name, "Mine")
        XCTAssertEqual(settings.margin, Settings.marginRange.upperBound)
    }

    func testAdjustedLayoutsAreKept() throws {
        var settings = Settings()
        let index = try XCTUnwrap(settings.commands.firstIndex { $0.id == "left" })
        XCTAssertNil(settings.commands[index].changedFrom)
        settings.commands[index].action = .tile(.columns(0, 5, of: 8))
        let decoded = try JSONDecoder().decode(Settings.self, from: JSONEncoder().encode(settings))
        XCTAssertEqual(decoded.commands[index].action, .tile(.columns(0, 5, of: 8)))
        XCTAssertEqual(decoded.commands[index].changedFrom, .tile(.leftHalf))
    }

    func testUnusableStoredLayoutsAreReplaced() {
        var settings = Settings()
        settings.commands[0].action = .tile(UnitRect(x: 0.5, y: 0, width: 3, height: 1))
        settings.normalize()
        XCTAssertEqual(settings.commands[0].action, .tile(.leftHalf))
    }

    func testHotkeyRules() {
        XCTAssertFalse(Hotkey(keyCode: 0, modifiers: []).isValid)
        XCTAssertFalse(Hotkey(keyCode: 0, modifiers: .shift).isValid)
        XCTAssertTrue(Hotkey(keyCode: 0, modifiers: .command).isValid)
        XCTAssertTrue(Hotkey(keyCode: 122, modifiers: []).isValid)
        XCTAssertEqual(HotkeyModifiers([.command, .control, .shift, .option]).symbols, "⌃⌥⇧⌘")
        let left = WindowCommand.defaults[0]
        XCTAssertEqual(Settings().conflict(for: left.hotkey!, excluding: "right")?.id, "left")
        XCTAssertNil(Settings().conflict(for: left.hotkey!, excluding: "left"))
    }
}
