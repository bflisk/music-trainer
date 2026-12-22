import XCTest
@testable import PracticeModel

final class PartsTests: XCTestCase {
    func testRegistryMakesAPart() throws {
        var r = PartRegistry()
        try r.register(FakePrompt.self, axis: .prompt)
        let p = try r.prompt(PartBox(kind: "fakePrompt", settings: .empty))
        XCTAssertEqual(p.box, PartBox(kind: "fakePrompt", settings: .empty))
        XCTAssertEqual(r.kinds(on: .prompt), ["fakePrompt"])
    }

    func testRegistryErrors() throws {
        var r = PartRegistry()
        try r.register(FakePrompt.self, axis: .prompt)
        XCTAssertThrowsError(try r.register(FakePrompt.self, axis: .response)) { XCTAssertEqual($0 as? RegistryError, .duplicateKind("fakePrompt")) }
        XCTAssertThrowsError(try r.prompt(PartBox(kind: "nope", settings: .empty))) { XCTAssertEqual($0 as? RegistryError, .unknownPart("nope")) }
        XCTAssertThrowsError(try r.evaluator(PartBox(kind: "fakePrompt", settings: .empty))) { XCTAssertEqual($0 as? RegistryError, .wrongAxis("fakePrompt")) }
    }

    func testBoxKeepsSettings() throws {
        var r = PartRegistry()
        try r.register(FakePrompt.self, axis: .prompt)
        let s = Settings(values: ["a": .number(1)])
        XCTAssertEqual(try r.prompt(PartBox(kind: "fakePrompt", settings: s)).settings, s)
    }
}
