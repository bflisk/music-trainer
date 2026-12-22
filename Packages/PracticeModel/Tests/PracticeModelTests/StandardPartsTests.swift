import XCTest
import MusicCore
@testable import PracticeModel

final class StandardPartsTests: XCTestCase {
    func testStandardRegistryContents() {
        let r = PartRegistry.standard
        XCTAssertEqual(r.kinds(on: .prompt), ["noteName", "interval", "notation", "chord", "clip"])
        XCTAssertEqual(r.kinds(on: .response), ["mic", "tap", "noResponse"])
        XCTAssertEqual(r.kinds(on: .evaluator), ["noEvaluator", "self"])
        XCTAssertEqual(r.kinds(on: .progression), ["fixed", "scheduledRamp", "checkedRamp"])
        XCTAssertEqual(r.kinds(on: .endCondition), ["lapCount", "duration"])
        XCTAssertEqual(r.kinds(on: .selector), ["random", "ordered", "weighted"])
    }

    func testEveryStandardDescriptorObeysTheRules() {
        let r = PartRegistry.standard
        for axis in PartAxis.allCases { for kind in r.kinds(on: axis) {
            for d in r.descriptors(kind: kind)! { XCTAssertTrue(d.problems().isEmpty, "\(kind).\(d.key)") }
        } }
    }

    func testSelfEvaluatorPassesTheTapThrough() {
        let e = SelfEvaluator(settings: .empty)
        let t = Target.note(pitchClass: 0, octave: nil)
        func ctx(_ v: Verdict?) -> GradeContext { GradeContext(timeBase: .standard(.metered), instrument: .guitar6, selfGrade: v) }
        XCTAssertEqual(e.grade(.none, target: t, context: ctx(.pass)).verdict, .pass)
        XCTAssertNil(e.grade(.none, target: t, context: ctx(nil)).verdict)
        XCTAssertNil(e.grade(.none, target: t, context: ctx(.pass)).score)
        XCTAssertNil(NoEvaluator(settings: .empty).grade(.none, target: t, context: ctx(.pass)).verdict)
    }

    func testConditionalCapabilities() {
        XCTAssertTrue(ClipPrompt(settings: .empty).provides.contains(.audibleDuringAnswer))
        XCTAssertFalse(ClipPrompt(settings: Settings(values: ["audiblePasses": .number(0), "silentPasses": .number(1)])).provides.contains(.audibleDuringAnswer))
        XCTAssertTrue(NotationPrompt(settings: Settings(values: ["disclosure": .text("heard")])).provides.contains(.promptEndsBeforeAnswer))
        XCTAssertFalse(NotationPrompt(settings: .empty).provides.contains(.promptEndsBeforeAnswer))
    }

    func testOnlyTheSelfEvaluatorUsesTheSelfGrade() {
        XCTAssertTrue(SelfEvaluator(settings: .empty).usesSelfGrade)
        XCTAssertFalse(NoEvaluator(settings: .empty).usesSelfGrade)
        let c = GradeContext(timeBase: .standard(.free), instrument: .guitar6, selfGrade: nil)
        XCTAssertNil(c.responseTimeMs)
    }
}
