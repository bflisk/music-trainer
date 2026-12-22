import Foundation
import MusicCore
import PracticeModel

// A descriptor that is hidden in basic mode.
private func detectorDescriptor(_ key: String, _ defaultValue: Double, _ range: ClosedRange<Double>, step: Double) -> SettingDescriptor {
    SettingDescriptor(
        key: key,
        defaultValue: .number(defaultValue),
        basic: nil,
        advanced: Constraint(range: range, step: step, choices: nil)
    )
}

public struct DetectorEvaluator: Evaluator {
    public static let kind = "detector"
    public static let descriptors: [SettingDescriptor] = [
        detectorDescriptor("centsRange", 25, 1...100, step: 1),
        detectorDescriptor("timingWindowMs", 50, 5...500, step: 5),
        detectorDescriptor("passPercent", 85, 1...100, step: 1),
        detectorDescriptor("pitchPoints", 10, 0...100, step: 1),
        detectorDescriptor("timingPoints", 10, 0...100, step: 1),
        detectorDescriptor("timingFullMs", 20, 0...500, step: 5),
        detectorDescriptor("timingZeroMs", 150, 0...1000, step: 5),
        detectorDescriptor("speedPoints", 10, 0...100, step: 1),
        detectorDescriptor("speedFullMs", 1000, 0...10000, step: 100),
        detectorDescriptor("speedZeroMs", 5000, 0...60000, step: 100),
        detectorDescriptor("extraPenalty", 2, 0...100, step: 1),
        detectorDescriptor("matchWindowMs", 150, 10...1000, step: 10)
    ]

    public let settings: Settings

    public init(settings: Settings) {
        self.settings = settings
    }

    public var requires: Set<Capability> { [.notesPerformance, .singleNoteTargets] }
    public var provides: Set<Capability> { [.verdict] }
    public var earnsPoints: Bool { true }

    private func number(_ key: String) -> Double {
        settings.number(key, DetectorEvaluator.descriptors)
    }

    public func grade(_ performance: Performance, target: Target, context: GradeContext) -> AttemptResult {
        guard case .notes(let notes) = performance else { return .ungraded }
        switch target {
        case .note(let pitchClass, let octave):
            return gradeNote(notes, pitchClass: pitchClass, octave: octave, context: context)
        case .phrase(let phrase):
            return gradePhrase(notes, phrase: phrase, context: context)
        case .interval, .chord, .clip:
            return .ungraded
        }
    }

    private func extraMeasurement(_ note: PlayedNote) -> PracticeModel.Measurement {
        PracticeModel.Measurement(
            targetIndex: nil,
            correct: false,
            centsError: note.centsError,
            timingErrorMs: nil,
            responseTimeMs: note.onsetMs
        )
    }

    private func gradeNote(_ notes: [PlayedNote], pitchClass: Int, octave: Int?, context: GradeContext) -> AttemptResult {
        let centsRange = number("centsRange")
        let range = context.instrument.range
        let targetClass = ((pitchClass % 12) + 12) % 12

        func isCorrect(_ note: PlayedNote) -> Bool {
            guard note.pitch.pitchClass == targetClass else { return false }
            if let octave = octave, note.pitch.octave != octave { return false }
            return abs(note.centsError) <= centsRange && range.contains(note.pitch)
        }

        var strict = false
        if case .free(_, _, let isStrict) = context.timeBase { strict = isStrict }

        var decidingIndex: Int?
        if strict {
            if !notes.isEmpty { decidingIndex = 0 }
        } else {
            decidingIndex = notes.firstIndex(where: isCorrect)
        }

        guard let index = decidingIndex else {
            var measurements = [PracticeModel.Measurement(targetIndex: 0, correct: false, centsError: nil, timingErrorMs: nil, responseTimeMs: nil)]
            for note in notes { measurements.append(extraMeasurement(note)) }
            return AttemptResult(verdict: .fail, score: 0, measurements: measurements)
        }

        let deciding = notes[index]
        if !isCorrect(deciding) {
            let wrong = PracticeModel.Measurement(
                targetIndex: 0,
                correct: false,
                centsError: deciding.centsError,
                timingErrorMs: nil,
                responseTimeMs: deciding.onsetMs
            )
            return AttemptResult(verdict: .fail, score: 0, measurements: [wrong])
        }

        let score = number("pitchPoints") + ScoreCurve.points(
            errorMs: deciding.onsetMs,
            fullMs: number("speedFullMs"),
            zeroMs: number("speedZeroMs"),
            maximum: number("speedPoints")
        )
        var measurements = [PracticeModel.Measurement(
            targetIndex: 0,
            correct: true,
            centsError: deciding.centsError,
            timingErrorMs: nil,
            responseTimeMs: deciding.onsetMs
        )]
        for note in notes[0..<index] { measurements.append(extraMeasurement(note)) }
        return AttemptResult(verdict: .pass, score: score, measurements: measurements)
    }

    private func gradePhrase(_ notes: [PlayedNote], phrase: Phrase, context: GradeContext) -> AttemptResult {
        let centsRange = number("centsRange")
        let timingWindowMs = number("timingWindowMs")
        let pitchPoints = number("pitchPoints")
        let timingPoints = number("timingPoints")
        let timingFullMs = number("timingFullMs")
        let timingZeroMs = number("timingZeroMs")
        let extraPenalty = number("extraPenalty")

        let targetTimes = RhythmGrid(timeBase: context.timeBase).targetTimesMs(phrase)
        let match = OnsetMatcher.match(
            targetsMs: targetTimes,
            onsetsMs: notes.map { $0.onsetMs },
            windowMs: number("matchWindowMs")
        )

        var measurements: [PracticeModel.Measurement] = []
        var points = 0.0
        var cleanCount = 0
        for (index, targetNote) in phrase.notes.enumerated() {
            guard index < match.onsetForTarget.count, let onsetIndex = match.onsetForTarget[index] else {
                measurements.append(PracticeModel.Measurement(targetIndex: index, correct: false, centsError: nil, timingErrorMs: nil, responseTimeMs: nil))
                continue
            }
            let played = notes[onsetIndex]
            let timingError = played.onsetMs - targetTimes[index]
            let pitchRight = pitchPoints == 0
                || (played.pitch == targetNote.pitch && abs(played.centsError) <= centsRange)
            if pitchRight { points += pitchPoints }
            points += ScoreCurve.points(errorMs: timingError, fullMs: timingFullMs, zeroMs: timingZeroMs, maximum: timingPoints)
            let clean = pitchRight && abs(timingError) <= timingWindowMs
            if clean { cleanCount += 1 }
            measurements.append(PracticeModel.Measurement(
                targetIndex: index,
                correct: clean,
                centsError: played.centsError,
                timingErrorMs: timingError,
                responseTimeMs: nil
            ))
        }
        for extraIndex in match.extras {
            measurements.append(extraMeasurement(notes[extraIndex]))
        }

        let score = max(0, points - extraPenalty * Double(match.extras.count))
        let total = phrase.notes.count + match.extras.count
        var pass = false
        if !phrase.notes.isEmpty && total > 0 {
            pass = Double(cleanCount) / Double(total) >= number("passPercent") / 100
        }
        return AttemptResult(verdict: pass ? .pass : .fail, score: score, measurements: measurements)
    }
}
