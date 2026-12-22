import XCTest
import MusicCore
@testable import PracticeModel

final class RoutineTests: XCTestCase {
    func testEffectiveMotifAppliesOverrides() throws {
        var lib = MotifLibrary(motifs: [:]); let m = Fixtures.noteQuiz(); lib.add(m)
        let slot = Slot(id: UUID(), motifID: m.id, baseValue: 8,
                        progression: nil,
                        endCondition: PartBox(kind: "duration", settings: Settings(values: ["seconds": .number(600)])))
        let routine = Routine(id: UUID(), name: "Thu", instrument: .guitar6, laps: 1, slots: [slot])
        let e = try routine.effectiveMotif(for: slot, library: lib, registry: Fixtures.registry())
        XCTAssertEqual(e.timeBase.baseValue, 8)
        XCTAssertEqual(e.timeBase.kind, m.timeBase.kind)
        XCTAssertEqual(e.endCondition.box.kind, "duration")
        XCTAssertEqual(e.progression.box, m.progression.box)
        XCTAssertEqual(e.id, m.id)
        XCTAssertEqual(lib.motifs[m.id]?.endCondition.box.kind, "lapCount")
    }

    func testSlotWithNoOverrideUsesTheDefaults() throws {
        var lib = MotifLibrary(motifs: [:]); let m = Fixtures.noteQuiz(); lib.add(m)
        let slot = Slot(id: UUID(), motifID: m.id, baseValue: nil, progression: nil, endCondition: nil)
        let routine = Routine(id: UUID(), name: "Mon", instrument: .guitar6, laps: 1, slots: [slot])
        XCTAssertEqual(try routine.effectiveMotif(for: slot, library: lib, registry: Fixtures.registry()), m)
    }

    func testErasedMotifThrows() {
        let slot = Slot(id: UUID(), motifID: UUID(), baseValue: nil, progression: nil, endCondition: nil)
        let routine = Routine(id: UUID(), name: "x", instrument: .guitar6, laps: 1, slots: [slot])
        XCTAssertThrowsError(try routine.effectiveMotif(for: slot, library: MotifLibrary(motifs: [:]), registry: Fixtures.registry())) {
            XCTAssertEqual($0 as? LibraryError, .missingMotif(slot.motifID))
        }
    }

    func testRoutinesUsingAMotif() {
        let id = UUID()
        let a = Routine(id: UUID(), name: "a", instrument: .guitar6, laps: 1, slots: [Slot(id: UUID(), motifID: id, baseValue: nil, progression: nil, endCondition: nil)])
        let b = Routine(id: UUID(), name: "b", instrument: .guitar6, laps: 1, slots: [])
        XCTAssertEqual(Routine.routines(using: id, in: [a, b]), [a.id])
    }
}
