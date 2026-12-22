import Foundation
import MusicCore
@testable import PracticeModel

struct FakePrompt: Prompt {
    static let kind = "fakePrompt"
    static let descriptors: [SettingDescriptor] = []
    let settings: Settings
    init(settings: Settings) { self.settings = settings }
}

struct FakeDetectorEvaluator: Evaluator {
    static let kind = "fakeDetector"
    static let descriptors: [SettingDescriptor] = []
    let settings: Settings
    init(settings: Settings) { self.settings = settings }
    var requires: Set<Capability> { [.notesPerformance, .singleNoteTargets] }
    var provides: Set<Capability> { [.verdict] }
    var earnsPoints: Bool { true }
    func grade(_ performance: Performance, target: Target, context: GradeContext) -> AttemptResult { .ungraded }
}

struct SequenceRandom: RandomSource {
    private let values: [Double]
    private var index = 0
    init(_ values: [Double]) { self.values = values }
    mutating func nextUnit() -> Double {
        guard !values.isEmpty else { return 0 }
        let v = values[min(index, values.count - 1)]
        index += 1
        return v
    }
}

struct TableStats: ItemStats {
    private let table: [String: [Verdict]]
    init(_ table: [String: [Verdict]]) { self.table = table }
    func recentVerdicts(itemID: String) -> [Verdict] { table[itemID] ?? [] }
}

enum Fixtures {
    static func noteQuiz(id: UUID = UUID()) -> Motif {
        Motif(
            id: id, name: "Note quiz", contentVersion: 1, timeBase: .standard(.free),
            prompt: NoteNamePrompt(settings: .empty), response: MicResponse(settings: .empty),
            evaluator: FakeDetectorEvaluator(settings: .empty), progression: FixedTempo(settings: .empty),
            endCondition: LapCount(settings: .empty), selector: RandomSelector(settings: .empty),
            pool: Pool(
                targets: [.note(pitchClass: 2, octave: nil), .note(pitchClass: 4, octave: nil), .note(pitchClass: 6, octave: nil)],
                transposition: [], inversions: false))
    }

    static func registry() -> PartRegistry {
        var registry = PartRegistry.standard
        do {
            try registry.register(FakeDetectorEvaluator.self, axis: .evaluator)
        } catch {
            preconditionFailure("Fixtures registry: \(error)")
        }
        return registry
    }
}
