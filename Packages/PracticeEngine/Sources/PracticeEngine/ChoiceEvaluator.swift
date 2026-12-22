import Foundation
import MusicCore
import PracticeModel

// A descriptor that is hidden in basic mode.
private func hiddenDescriptor(_ key: String, _ defaultValue: Double, _ range: ClosedRange<Double>, step: Double) -> SettingDescriptor {
    SettingDescriptor(
        key: key,
        defaultValue: .number(defaultValue),
        basic: nil,
        advanced: Constraint(range: range, step: step, choices: nil)
    )
}

public struct ChoiceEvaluator: Evaluator {
    public static let kind = "choice"
    public static let descriptors: [SettingDescriptor] = [
        hiddenDescriptor("pitchPoints", 10, 0...100, step: 1),
        hiddenDescriptor("speedPoints", 10, 0...100, step: 1),
        hiddenDescriptor("speedFullMs", 1000, 0...10000, step: 100),
        hiddenDescriptor("speedZeroMs", 5000, 0...60000, step: 100)
    ]

    public let settings: Settings

    public init(settings: Settings) {
        self.settings = settings
    }

    public var requires: Set<Capability> { [.choicePerformance, .twoOrMoreLabels] }
    public var provides: Set<Capability> { [.verdict] }
    public var earnsPoints: Bool { true }

    public func grade(_ performance: Performance, target: Target, context: GradeContext) -> AttemptResult {
        guard case .choice(let label) = performance else {
            let timeout = PracticeModel.Measurement(targetIndex: 0, correct: false, centsError: nil, timingErrorMs: nil, responseTimeMs: nil)
            return AttemptResult(verdict: .fail, score: 0, measurements: [timeout])
        }
        let correct = label == target.answerLabel
        var score = 0.0
        if correct {
            score = settings.number("pitchPoints", ChoiceEvaluator.descriptors)
            if let responseTimeMs = context.responseTimeMs {
                score += ScoreCurve.points(
                    errorMs: responseTimeMs,
                    fullMs: settings.number("speedFullMs", ChoiceEvaluator.descriptors),
                    zeroMs: settings.number("speedZeroMs", ChoiceEvaluator.descriptors),
                    maximum: settings.number("speedPoints", ChoiceEvaluator.descriptors)
                )
            }
        }
        let measurement = PracticeModel.Measurement(
            targetIndex: 0,
            correct: correct,
            centsError: nil,
            timingErrorMs: nil,
            responseTimeMs: context.responseTimeMs
        )
        return AttemptResult(verdict: correct ? .pass : .fail, score: score, measurements: [measurement])
    }

    public static func acceptedLabels(for target: Target, in pool: [Target]) -> [String] {
        guard case .chord(let chord) = target else { return [target.answerLabel] }
        var qualities: [ChordQuality] = []
        for item in pool {
            if case .chord(let other) = item, !qualities.contains(other.quality) {
                qualities.append(other.quality)
            }
        }
        let matches = ChordMatcher.matches(sounding: Set(chord.pitchClasses), among: qualities)
        var labels = matches.map { $0.name.isEmpty ? "maj" : $0.name }
        let own = target.answerLabel
        if !labels.contains(own) {
            labels.insert(own, at: 0)
        }
        return labels
    }
}

public struct ImprovEvaluator: Evaluator {
    public static let kind = "improv"
    public static let descriptors: [SettingDescriptor] = []

    public let settings: Settings

    public init(settings: Settings) {
        self.settings = settings
    }

    public var requires: Set<Capability> { [.notesPerformance] }
    public var provides: Set<Capability> { [] }
    public var earnsPoints: Bool { false }

    public func grade(_ performance: Performance, target: Target, context: GradeContext) -> AttemptResult {
        guard case .notes(let notes) = performance else { return .ungraded }
        var chordTones: Set<Int>?
        if case .chord(let chord) = target {
            chordTones = Set(chord.pitchClasses)
        }
        let measurements = notes.map { note -> PracticeModel.Measurement in
            var correct: Bool?
            if let tones = chordTones {
                correct = tones.contains(note.pitch.pitchClass)
            }
            return PracticeModel.Measurement(
                targetIndex: nil,
                correct: correct,
                centsError: note.centsError,
                timingErrorMs: nil,
                responseTimeMs: note.onsetMs
            )
        }
        return AttemptResult(verdict: nil, score: nil, measurements: measurements)
    }

    public static func adherence(_ result: AttemptResult) -> Double? {
        let judged = result.measurements.compactMap { $0.correct }
        if judged.isEmpty { return nil }
        let right = judged.filter { $0 }.count
        return Double(right) / Double(judged.count)
    }
}

public extension TapQuiz {
    static func buttons(labels: [String], target: String, random: inout any RandomSource) -> [String] {
        if labels.count <= maximumButtons { return labels }
        var others = labels.filter { $0 != target }
        var chosen: [String] = []
        for _ in 0..<(maximumButtons - 1) {
            if others.isEmpty { break }
            let index = min(Int(random.nextUnit() * Double(others.count)), others.count - 1)
            chosen.append(others.remove(at: index))
        }
        return labels.filter { $0 == target || chosen.contains($0) }
    }
}
