import XCTest
import MusicCore
@testable import PracticeModel

final class MotifTests: XCTestCase {
    func testVersionRule() throws {
        var lib = MotifLibrary(motifs: [:]); let m = Fixtures.noteQuiz(); lib.add(m)
        var renamed = m; renamed.name = "New name"; renamed.timeBase = m.timeBase.withBaseValue(9)
        try lib.update(renamed)
        XCTAssertEqual(lib.motifs[m.id]?.contentVersion, 1)

        var repooled = renamed
        repooled.pool = Pool(targets: [.note(pitchClass: 0, octave: nil)], transposition: [], inversions: false)
        try lib.update(repooled)
        XCTAssertEqual(lib.motifs[m.id]?.contentVersion, 2)

        var regraded = lib.motifs[m.id]!; regraded.evaluator = SelfEvaluator(settings: .empty)
        try lib.update(regraded)
        XCTAssertEqual(lib.motifs[m.id]?.contentVersion, 3)

        var tuned = lib.motifs[m.id]!; tuned.evaluator = SelfEvaluator(settings: Settings(values: ["x": .number(1)]))
        try lib.update(tuned)
        XCTAssertEqual(lib.motifs[m.id]?.contentVersion, 3)
    }

    func testLibraryCanChangeTheTimeBaseKind() throws {
        var lib = MotifLibrary(motifs: [:]); let m = Fixtures.noteQuiz(); lib.add(m)
        var metered = m; metered.timeBase = .standard(.metered)
        XCTAssertNoThrow(try lib.update(metered))
    }

    func testDuplicateStartsClean() throws {
        var lib = MotifLibrary(motifs: [:]); var m = Fixtures.noteQuiz(); m.contentVersion = 4; lib.add(m)
        let copy = try lib.duplicate(id: m.id, newID: UUID())
        XCTAssertNotEqual(copy.id, m.id)
        XCTAssertEqual(copy.contentVersion, 1)
        XCTAssertEqual(copy.name, m.name + " copy")
        XCTAssertEqual(lib.motifs.count, 2)
    }
}
