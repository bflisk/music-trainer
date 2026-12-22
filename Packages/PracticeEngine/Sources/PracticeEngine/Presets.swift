import Foundation
import MusicCore
import PracticeModel

public extension PartRegistry {
    /// The standard parts, then the detector, choice, and improv evaluators.
    static var engine: PartRegistry {
        var registry = PartRegistry.standard
        do {
            try registry.register(DetectorEvaluator.self, axis: .evaluator)
            try registry.register(ChoiceEvaluator.self, axis: .evaluator)
            try registry.register(ImprovEvaluator.self, axis: .evaluator)
        } catch {
            preconditionFailure("The engine part registry has a duplicate kind: \(error)")
        }
        return registry
    }
}

public struct Preset: Equatable, Sendable, Identifiable {
    public let id: String
    public let name: String
    public let timeBases: [TimeBaseKind]       // the first one is the default
    public let prompt: PartBox
    public let response: PartBox
    public let evaluator: PartBox

    public init(id: String, name: String, timeBases: [TimeBaseKind], prompt: PartBox, response: PartBox, evaluator: PartBox) {
        self.id = id
        self.name = name
        self.timeBases = timeBases
        self.prompt = prompt
        self.response = response
        self.evaluator = evaluator
    }

    private static func box(_ kind: String, _ settings: Settings = .empty) -> PartBox {
        PartBox(kind: kind, settings: settings)
    }

    public static let all: [Preset] = [
        Preset(id: "noteQuiz", name: "Note quiz", timeBases: [.free, .metered],
               prompt: box(NoteNamePrompt.kind), response: box(MicResponse.kind), evaluator: box(DetectorEvaluator.kind)),
        Preset(id: "intervalQuiz", name: "Interval quiz", timeBases: [.free, .metered],
               prompt: box(IntervalPrompt.kind), response: box(MicResponse.kind), evaluator: box(DetectorEvaluator.kind)),
        Preset(id: "phrase", name: "Phrase", timeBases: [.metered],
               prompt: box(NotationPrompt.kind), response: box(MicResponse.kind), evaluator: box(DetectorEvaluator.kind)),
        Preset(id: "rhythm", name: "Rhythm", timeBases: [.metered],
               prompt: box(NotationPrompt.kind), response: box(MicResponse.kind),
               evaluator: box(DetectorEvaluator.kind, Settings.empty.setting("pitchPoints", .number(0)))),
        Preset(id: "technique", name: "Technique drill", timeBases: [.metered],
               prompt: box(NotationPrompt.kind), response: box(MicResponse.kind), evaluator: box(SelfEvaluator.kind)),
        Preset(id: "chordChanges", name: "Chord changes", timeBases: [.metered],
               prompt: box(ChordPrompt.kind), response: box(MicResponse.kind), evaluator: box(SelfEvaluator.kind)),
        Preset(id: "improvisation", name: "Improvisation", timeBases: [.metered],
               prompt: box(ChordPrompt.kind), response: box(MicResponse.kind), evaluator: box(ImprovEvaluator.kind)),
        Preset(id: "earQuiz", name: "Ear quiz", timeBases: [.free],
               prompt: box(ChordPrompt.kind, Settings.empty.setting("audible", .bool(true))),
               response: box(TapResponse.kind), evaluator: box(ChoiceEvaluator.kind)),
        Preset(id: "mediaLoop", name: "Media loop", timeBases: [.clip],
               prompt: box(ClipPrompt.kind), response: box(NoResponse.kind), evaluator: box(NoEvaluator.kind))
    ]

    public func makeMotif(id: UUID, pool: Pool, registry: PartRegistry) throws -> Motif {
        let firstTimeBase = timeBases.first ?? .free
        return Motif(
            id: id,
            name: name,
            contentVersion: 1,
            timeBase: TimeBase.standard(firstTimeBase),
            prompt: try registry.prompt(prompt),
            response: try registry.response(response),
            evaluator: try registry.evaluator(evaluator),
            progression: try registry.progression(Preset.box(FixedTempo.kind)),
            endCondition: try registry.endCondition(Preset.box(LapCount.kind)),
            selector: try registry.selector(Preset.box(RandomSelector.kind)),
            pool: pool)
    }
}
