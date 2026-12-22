import XCTest
import MusicCore
@testable import PracticeModel

final class SeedCodecTests: XCTestCase {
    var motif: Motif!
    var library: MotifLibrary!
    var routine: Routine!
    var codec: SeedCodec!

    override func setUp() {
        super.setUp()
        var m = Fixtures.noteQuiz()
        m.contentVersion = 5
        motif = m
        library = MotifLibrary(motifs: [m.id: m])
        routine = Routine(
            id: UUID(), name: "Mon", instrument: .guitar6, laps: 1,
            slots: [
                Slot(id: UUID(), motifID: m.id, baseValue: nil, progression: nil, endCondition: nil),
                Slot(id: UUID(), motifID: m.id, baseValue: 8, progression: nil,
                     endCondition: PartBox(kind: "duration", settings: .empty))
            ])
        codec = SeedCodec(registry: Fixtures.registry())
    }

    func testRoundTrip() throws {
        let seed = try codec.encode(routine: routine, library: library)
        XCTAssertTrue(seed.hasPrefix("MT1."))
        let got = try codec.decode(seed)
        XCTAssertEqual(got.motifs.count, 1)                              // one motif, two slots
        XCTAssertNotEqual(got.motifs[0].id, motif.id)
        XCTAssertEqual(got.motifs[0].contentVersion, 1)
        XCTAssertEqual(MotifRecord(got.motifs[0]).pool, motif.pool)
        XCTAssertEqual(got.motifs[0].evaluator.box, motif.evaluator.box)
        XCTAssertEqual(got.routine.name, "Mon")
        XCTAssertEqual(got.routine.instrument, .guitar6)
        XCTAssertEqual(got.routine.slots.map { $0.motifID }, [got.motifs[0].id, got.motifs[0].id])
        XCTAssertEqual(got.routine.slots[1].baseValue, 8)
        XCTAssertEqual(got.routine.slots[1].endCondition?.kind, "duration")
        XCTAssertNotEqual(got.routine.id, routine.id)
        XCTAssertTrue(got.issues.isEmpty)
    }

    func testBadInput() {
        for bad in ["", "hello", "MT1.", "MT1.!!!!", "MT2.abcd"] {
            XCTAssertThrowsError(try codec.decode(bad), bad) { XCTAssertEqual($0 as? SeedError, .notASeed) }
        }
    }

    func testDecodeRefusesBadLapCounts() throws {
        var noLaps = routine!; noLaps.laps = 0
        var noSlots = routine!; noSlots.slots = []
        for bad in [noLaps, noSlots] {
            let doc = SeedDocument(formatVersion: SeedCodec.formatVersion, routine: bad,
                                   motifs: [MotifRecord(motif)], customChordQualities: [])
            let seed = try codec.pack(doc)
            XCTAssertThrowsError(try codec.decode(seed)) { XCTAssertEqual($0 as? SeedError, .notASeed) }
        }
    }

    func testCutOffSeedIsNotASeed() throws {
        let seed = try codec.encode(routine: routine, library: library)
        XCTAssertThrowsError(try codec.decode(String(seed.prefix(seed.count / 2)))) { XCTAssertEqual($0 as? SeedError, .notASeed) }
    }

    func testWhiteSpaceAroundTheSeed() throws {
        let seed = try codec.encode(routine: routine, library: library)
        XCTAssertNoThrow(try codec.decode("  \n" + seed + "\n "))
    }

    func testNewerFormatIsRefused() throws {
        let doc = SeedDocument(formatVersion: 2, routine: routine, motifs: [], customChordQualities: [])
        XCTAssertThrowsError(try codec.decode(try codec.pack(doc))) { XCTAssertEqual($0 as? SeedError, .newerFormat(2)) }
    }

    func testUnknownPart() throws {
        let seed = try codec.encode(routine: routine, library: library)
        let plain = SeedCodec(registry: .standard)                       // has no "fakeDetector"
        XCTAssertThrowsError(try plain.decode(seed)) { XCTAssertEqual($0 as? SeedError, .unknownPart("fakeDetector")) }
    }

    func testTooLargeNamesTheLargestMotif() {
        let small = SeedCodec(registry: Fixtures.registry(), maximumCharacters: 10)
        XCTAssertThrowsError(try small.encode(routine: routine, library: library)) {
            guard case .tooLarge(_, let name)? = $0 as? SeedError else { return XCTFail() }
            XCTAssertEqual(name, motif.name)
        }
    }

    func testMissingMotif() {
        XCTAssertThrowsError(try codec.encode(routine: routine, library: MotifLibrary(motifs: [:]))) {
            XCTAssertEqual($0 as? SeedError, .missingMotif(motif.id))
        }
    }

    func testCustomQualityAndLocalClipTravel() throws {
        let custom = ChordQuality(id: "7#9", name: "7#9", intervals: [0, 4, 7, 10, 15], family: .custom, isCustom: true)
        let ref = MediaRef(id: UUID(), source: .localFile, displayName: "Solo", durationSeconds: 30, youTubeID: nil)
        var m = motif!; m.pool = Pool(targets: [.chord(Chord(root: 0, quality: custom, inversion: 0)),
                                                .clip(ClipTarget(media: ref, start: 2, end: 8))], transposition: [], inversions: false)
        var lib = library!; try lib.update(m)
        let got = try codec.decode(try codec.encode(routine: routine, library: lib))
        XCTAssertEqual(got.customChordQualities, [custom])
        guard case .clip(let c) = got.motifs[0].pool.targets[1] else { return XCTFail() }
        XCTAssertNotEqual(c.media.id, ref.id)                            // a placeholder: the receiver attaches a file
        XCTAssertEqual(c.media.displayName, "Solo")
        XCTAssertEqual(c.start, 2); XCTAssertEqual(c.end, 8)
        XCTAssertFalse(got.issues.isEmpty)                               // the fake detector cannot grade this pool: reported, not refused
    }
}
