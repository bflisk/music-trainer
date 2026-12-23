import XCTest
@testable import PracticeEngine
import PracticeModel
import MusicCore

final class RunnerPlanTests: XCTestCase {
    private let m120 = TimeBase.metered(tempo: 120, beatsPerBar: 4, beatUnit: 4)

    private func q(_ id: String) -> ChordQuality {
        BuiltInCatalogs.chordQualities.row(id: id)!
    }

    /// One local clip target from 10 to 20 with that media id.
    private func clipPool(id: UUID) -> Pool {
        let media = MediaRef(id: id, source: .localFile, displayName: "clip", durationSeconds: 30, youTubeID: nil)
        return Pool(targets: [.clip(ClipTarget(media: media, start: 10, end: 20))], transposition: [], inversions: false)
    }

    /// Calls `next()` until `.finished`. Answers each attempt. Returns a short name for each segment.
    private func segments(_ r: RoutineRunner, answer: Performance) -> [String] {
        var names: [String] = []
        while true {
            switch r.next() {
            case .countIn(let seconds, _): names.append("countIn \(seconds)")
            case .attempt:
                names.append("attempt")
                r.finishAttempt(answer, responseTimeMs: nil)
            case .rest(let seconds, _): names.append("rest \(seconds)")
            case .skipped(let index): names.append("skipped \(index)")
            case .finished:
                names.append("finished")
                return names
            }
        }
    }

    func testIntervalBecomesANoteWithAReferencePitch() {
        let pool = Pool(targets: [.interval(semitones: 4, ascending: true), .interval(semitones: 7, ascending: false)], transposition: [], inversions: false)
        let r = Make.runner([Make.ordered(Make.motif("intervalQuiz", pool: pool, laps: 2))], random: [0])
        guard case .attempt(let up) = r.next() else { return XCTFail() }
        XCTAssertEqual(up.target, .interval(semitones: 4, ascending: true))
        XCTAssertEqual(up.referencePitch, Pitch(midi: 40))                    // the lowest valid root on the guitar
        XCTAssertEqual(up.gradedTarget, .note(pitchClass: 8, octave: 2))      // MIDI 44
        XCTAssertEqual(up.promptSeconds, 1)
        r.finishAttempt(Make.played(44, at: 500), responseTimeMs: nil)
        XCTAssertEqual(r.attempts[0].result.verdict, .pass)
        _ = r.next()                                                          // the rest
        guard case .attempt(let down) = r.next() else { return XCTFail() }
        XCTAssertEqual(down.referencePitch, Pitch(midi: 47))
        XCTAssertEqual(down.gradedTarget, .note(pitchClass: 4, octave: 2))    // MIDI 40
    }

    func testATapQuizOfIntervalsGradesTheAnswerLabel() {
        let pool = Pool(targets: [.interval(semitones: 4, ascending: true), .interval(semitones: 7, ascending: true)], transposition: [], inversions: false)
        var m = Make.motif("earQuiz", pool: pool, laps: 2)
        m.prompt = IntervalPrompt(settings: .empty)
        let r = Make.runner([Make.ordered(m)])
        guard case .attempt(let plan) = r.next() else { return XCTFail() }
        XCTAssertEqual(plan.gradedTarget, plan.target)                        // no mic, so no note target
        XCTAssertEqual(plan.referencePitch, Pitch(midi: 40))                  // the host still needs the root
        r.finishAttempt(.choice(plan.target.answerLabel), responseTimeMs: nil)
        XCTAssertEqual(r.attempts[0].result.verdict, .pass)
    }

    func testAnIntervalBeyondTheRangeHasNoReferencePitch() {
        for target in [Target.interval(semitones: Int.max, ascending: true), Target.interval(semitones: Int.min, ascending: false)] {
            let pool = Pool(targets: [target], transposition: [], inversions: false)
            let r = Make.runner([Make.motif("intervalQuiz", pool: pool)])
            guard case .attempt(let plan) = r.next() else { return XCTFail() }
            XCTAssertNil(plan.referencePitch)
            XCTAssertEqual(plan.gradedTarget, target)
        }
    }

    func testClipPassesAlternateAndTheMicFollowsTheRoute() {
        func loop(headphones: Bool) -> RoutineRunner {
            var m = Make.motif("mediaLoop", pool: clipPool(id: UUID()), laps: 4)
            m.prompt = ClipPrompt(settings: Settings(values: ["audiblePasses": .number(1), "silentPasses": .number(1)]))
            m.response = MicResponse(settings: .empty)
            return Make.runner([m], headphones: headphones)
        }
        let speaker = loop(headphones: false)
        XCTAssertEqual(segments(speaker, answer: Make.played(60, at: 0)), ["countIn 2.0", "attempt", "attempt", "attempt", "attempt", "finished"])
        XCTAssertEqual(speaker.attempts.map { $0.plan.passKind }, [.audible, .silent, .audible, .silent])
        XCTAssertEqual(speaker.attempts.map { $0.plan.micOpen }, [false, true, false, true])
        XCTAssertEqual(speaker.attempts.map { $0.micClosedByRule }, [true, false, true, false])
        XCTAssertTrue(speaker.attempts.allSatisfy { $0.counted })
        XCTAssertEqual(speaker.attempts[0].plan.listenSeconds, 10)
        XCTAssertEqual(speaker.slotsNeedingHeadphones(), [0])
        let phones = loop(headphones: true)
        _ = segments(phones, answer: Make.played(60, at: 0))
        XCTAssertEqual(phones.attempts.map { $0.plan.micOpen }, [true, true, true, true])
        XCTAssertEqual(phones.slotsNeedingHeadphones(), [])
    }

    func testAnOpenMicWithNoOnsetDoesNotCount() {
        let r = Make.runner([Make.motif("noteQuiz", pool: Make.notes([0]))])
        _ = r.next(); r.finishAttempt(.notes([]), responseTimeMs: nil)
        XCTAssertFalse(r.attempts[0].counted)
    }

    func testAudibleClickClosesTheMicOnTheSpeaker() {
        let loud = TimeBase.metered(tempo: 120, beatsPerBar: 4, beatUnit: 4, options: Settings(values: ["audibleClick": .bool(true)]))
        let r = Make.runner([Make.motif("phrase", pool: Make.onePhrase(), timeBase: loud), Make.motif("noteQuiz", pool: Make.notes([0]))])
        XCTAssertEqual(r.slotsNeedingHeadphones(), [0])
        _ = r.next()
        guard case .attempt(let plan) = r.next() else { return XCTFail() }
        XCTAssertFalse(plan.micOpen)
        r.finishAttempt(Make.played(60, at: 0), responseTimeMs: nil)
        XCTAssertEqual(r.attempts[0].result, .ungraded)
        XCTAssertTrue(r.attempts[0].micClosedByRule)
    }

    func testMissingMediaSkipsTheMotif() {
        let gone = UUID()
        let r = Make.runner([Make.motif("mediaLoop", pool: clipPool(id: gone)), Make.motif("noteQuiz", pool: Make.notes([0]))], missing: [gone])
        XCTAssertEqual(segments(r, answer: Make.played(48, at: 0)), ["skipped 0", "attempt", "finished"])
        XCTAssertEqual(r.skips.count, 1); XCTAssertEqual(r.skips[0].slotIndex, 0)
        XCTAssertEqual(r.skips[0].reason, .missingMedia)
        XCTAssertEqual(r.status, .finished)
    }

    func testAnEmptyPoolSkipsTheMotif() {                                     // Review Focus 3
        let empty = Pool(targets: [], transposition: [], inversions: false)
        let r = Make.runner([Make.motif("noteQuiz", pool: empty), Make.motif("noteQuiz", pool: Make.notes([0]))])
        XCTAssertEqual(segments(r, answer: Make.played(48, at: 0)), ["skipped 0", "attempt", "finished"])
        XCTAssertEqual(r.skips.first?.reason, .emptyPool)
    }

    func testAnEmptyPoolSkipsTheMotifBeforeItsCountIn() {
        let empty = Pool(targets: [], transposition: [], inversions: false)
        let r = Make.runner([Make.motif("phrase", pool: empty, timeBase: m120), Make.motif("noteQuiz", pool: Make.notes([0]))])
        XCTAssertEqual(segments(r, answer: Make.played(48, at: 0)), ["skipped 0", "attempt", "finished"])
    }

    func testEarQuizAcceptsEveryMatchingQuality() {
        let pool = Pool(targets: [.chord(Chord(root: 0, quality: q("6"), inversion: 0)), .chord(Chord(root: 9, quality: q("m7"), inversion: 0))],
                        transposition: [], inversions: false)
        let r = Make.runner([Make.ordered(Make.motif("earQuiz", pool: pool, laps: 2))])
        guard case .attempt(let plan) = r.next() else { return XCTFail() }
        XCTAssertEqual(plan.acceptedLabels, ["6", "m7"]); XCTAssertEqual(plan.buttons, ["6", "m7"])
        XCTAssertEqual(plan.promptSeconds, 2); XCTAssertFalse(plan.micOpen)
        r.finishAttempt(.choice("m7"), responseTimeMs: 500)
        XCTAssertEqual(r.attempts[0].result.verdict, .pass); XCTAssertEqual(r.attempts[0].result.score, 20)
        XCTAssertEqual(r.attempts[0].result.measurements[0].responseTimeMs, 500)
        _ = r.next(); _ = r.next()
        r.finishAttempt(.none, responseTimeMs: nil)                           // a timeout
        XCTAssertEqual(r.attempts[1].result.verdict, .fail); XCTAssertFalse(r.attempts[1].counted)
    }

    func testARampLapGetsACountIn() {
        var m = Make.motif("phrase", pool: Make.onePhrase(), timeBase: m120, laps: 2)
        m.progression = ScheduledRamp(settings: Settings(values: ["span": .number(8), "step": .number(4)]))
        let r = Make.runner([m])
        XCTAssertEqual(segments(r, answer: Make.played(60, at: 0)),
                       ["countIn 2.0", "attempt", "attempt", "attempt", "countIn 2.0", "attempt", "attempt", "attempt", "finished"])
        XCTAssertEqual(r.attempts.map { $0.plan.value }, [120, 124, 128, 120, 124, 128])
        XCTAssertEqual(r.attempts.map { $0.plan.base }, [120, 120, 120, 120, 120, 120])
        XCTAssertEqual(r.laps.map { $0.attempts }, [3, 3])
    }

    func testSegmentsCarryTheTimeBaseOfTheAttempt() {
        let m120 = Make.metered(120); let m124 = Make.metered(124); let m128 = Make.metered(128)
        let one = Make.onePhrase()
        let twoPhrases = Pool(targets: one.targets + one.targets, transposition: [], inversions: false)   // 2 items, so a rest is 1 bar
        var m = Make.motif("phrase", pool: twoPhrases, timeBase: m120, laps: 2)
        m.progression = ScheduledRamp(settings: Settings(values: ["span": .number(8), "step": .number(4)]))
        let r = Make.runner([m])
        XCTAssertEqual(r.next(), .countIn(seconds: 2, timeBase: m120))
        guard case .attempt(let first) = r.next() else { return XCTFail() }
        XCTAssertEqual(first.timeBase, m120)
        r.finishAttempt(Make.played(60, at: 0), responseTimeMs: nil)
        XCTAssertEqual(r.next(), .rest(seconds: 240.0 / 124.0, timeBase: m124))   // 1 bar at the tempo of the next attempt
        guard case .attempt(let second) = r.next() else { return XCTFail() }
        XCTAssertEqual(second.value, 124); XCTAssertEqual(second.timeBase, m124)
        r.finishAttempt(Make.played(60, at: 0), responseTimeMs: nil)
        XCTAssertEqual(r.next(), .rest(seconds: 240.0 / 128.0, timeBase: m128))
        guard case .attempt(let third) = r.next() else { return XCTFail() }
        XCTAssertEqual(third.value, 128); XCTAssertEqual(third.timeBase, m128)
        r.finishAttempt(Make.played(60, at: 0), responseTimeMs: nil)
        XCTAssertEqual(r.next(), .countIn(seconds: 2, timeBase: m120))            // the second motif lap starts at 120
    }

    func testEachMotifReadsItsOwnStats() {
        var a = Make.motif("noteQuiz", pool: Make.notes([0, 2]))
        a.selector = WeightedSelector(settings: .empty)
        var b = Make.motif("noteQuiz", pool: Make.notes([0, 2]))
        b.selector = WeightedSelector(settings: .empty)
        // The item IDs are "0/0/0" and "1/0/0" in both motifs.
        let statsA = MapStats(["0/0/0": [.pass, .pass, .pass, .pass, .pass]])   // weights 1 and 3
        let statsB = MapStats(["1/0/0": [.pass, .pass, .pass, .pass, .pass]])   // weights 3 and 1
        let r = Make.runner([a, b], random: [0.3], stats: [a.id: statsA, b.id: statsB])
        var picked: [String] = []
        while true {
            switch r.next() {
            case .attempt(let p): picked.append(p.itemID); r.finishAttempt(Make.played(48, at: 0), responseTimeMs: nil)
            case .finished: XCTAssertEqual(picked, ["1/0/0", "0/0/0"]); return
            default: continue
            }
        }
    }
}
