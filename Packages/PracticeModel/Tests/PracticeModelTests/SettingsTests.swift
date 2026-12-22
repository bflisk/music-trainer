import XCTest
@testable import PracticeModel

final class SettingsTests: XCTestCase {
    let bpm = SettingDescriptor(key: "tempo", defaultValue: .number(120),
        basic: Constraint(range: 40...240, step: 10, choices: nil),
        advanced: Constraint(range: 40...240, step: 0.1, choices: nil))
    let pause = SettingDescriptor(key: "pauseSeconds", defaultValue: .number(0.5),
        basic: nil, advanced: Constraint(range: 0...10, step: 0.1, choices: nil))

    func testStepAndRange() {
        XCTAssertTrue(bpm.basic!.allows(.number(120)))
        XCTAssertFalse(bpm.basic!.allows(.number(125)))
        XCTAssertTrue(bpm.advanced.allows(.number(120.3)))
        XCTAssertFalse(bpm.advanced.allows(.number(241)))
        XCTAssertFalse(bpm.advanced.allows(.text("x")))
    }

    func testDescriptorRules() {
        XCTAssertTrue(bpm.problems().isEmpty)
        XCTAssertTrue(pause.problems().isEmpty)
        let bad = SettingDescriptor(key: "k", defaultValue: .number(5),
            basic: Constraint(range: 0...100, step: 10, choices: nil),
            advanced: Constraint(range: 0...50, step: 10, choices: nil))
        XCTAssertEqual(bad.problems().count, 2)
    }

    func testEditState() {
        XCTAssertEqual(bpm.editState(value: .number(120), mode: .basic), .editable(bpm.basic!))
        XCTAssertEqual(bpm.editState(value: .number(120.3), mode: .basic), .readOnly)
        XCTAssertEqual(bpm.editState(value: .number(120.3), mode: .advanced), .editable(bpm.advanced))
        XCTAssertEqual(pause.editState(value: .number(0.5), mode: .basic), .hidden)
        XCTAssertEqual(pause.editState(value: .number(2), mode: .basic), .readOnly)
    }

    func testIntegerClampsAndSurvivesBadValues() {
        let d = SettingDescriptor(key: "n", defaultValue: .number(1),
            basic: nil, advanced: Constraint(range: 1...99, step: 1, choices: nil))
        XCTAssertEqual(Settings.empty.setting("n", .number(1e30)).integer("n", [d]), 99)
        XCTAssertEqual(Settings.empty.setting("n", .number(-5)).integer("n", [d]), 1)
        XCTAssertEqual(Settings.empty.setting("n", .number(.nan)).integer("n", [d]), 1)
        XCTAssertEqual(Settings.empty.setting("n", .number(7)).integer("n", [d]), 7)
    }

    func testReadersFallBackToDefault() {
        let s = Settings.empty.setting("tempo", .text("wrong type"))
        XCTAssertEqual(s.number("tempo", [bpm]), 120)
        XCTAssertEqual(Settings.empty.number("missing", [bpm]), 0)
    }
}
