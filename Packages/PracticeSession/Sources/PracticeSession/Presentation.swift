import Foundation
import MusicCore
import PracticeModel
import PracticeEngine

public enum Tab {
    /// Six lines, high e first: "e|", "B|", "G|", "D|", "A|", "E|". Each note is one column: "-" and then its fret,
    /// padded with "-" on the right to the widest fret of the phrase. The other strings get dashes of the same width.
    /// Each line ends with "-|". A note with no position uses the first entry of `instrument.positions(for:)`.
    /// An instrument with another number of strings labels each line with the pitch class of its open string.
    public static func lines(_ phrase: Phrase, instrument: Instrument) -> [String] {
        let strings = instrument.openStrings.count
        let labels: [String] = strings == 6
            ? ["E", "A", "D", "G", "B", "e"]
            : instrument.openStrings.map { Pitch.pitchClassNames[$0.pitchClass] }
        let positions: [FretPosition?] = phrase.notes.map { note in
            note.position ?? instrument.positions(for: note.pitch).first
        }
        let width = positions.compactMap { $0.map { String($0.fret).count } }.max() ?? 1
        var result: [String] = []
        for string in stride(from: strings - 1, through: 0, by: -1) {
            var line = labels[string] + "|"
            for position in positions {
                var column = "-"
                if let position = position, position.string == string {
                    column += String(position.fret)
                }
                line += column.padding(toLength: width + 1, withPad: "-", startingAt: 0)
            }
            result.append(line + "-|")
        }
        return result
    }
}

public struct PromptDisplay: Equatable, Sendable {
    public let title: String
    public let detail: String?
    public let tab: [String]?

    public init(title: String, detail: String?, tab: [String]?) {
        self.title = title
        self.detail = detail
        self.tab = tab
    }
}

public enum PromptText {
    public static func display(plan: AttemptPlan, motif: PracticeModel.Motif, instrument: Instrument) -> PromptDisplay {
        let settings = motif.prompt.settings
        switch plan.target {
        case .note(let pitchClass, let octave):
            let title: String
            if let octave = octave {
                title = Pitch(midi: (octave + 1) * 12 + pitchClass).name
            } else {
                title = Pitch.pitchClassNames[((pitchClass % 12) + 12) % 12]
            }
            var detail: String?
            if type(of: motif.prompt).kind == NoteNamePrompt.kind,
               settings.bool("showRegister", NoteNamePrompt.descriptors) {
                let range = instrument.range
                detail = range.low.name + "\u{2013}" + range.high.name
            }
            return PromptDisplay(title: title, detail: detail, tab: nil)
        case .interval(_, let ascending):
            let blind = type(of: motif.prompt).kind == IntervalPrompt.kind
                && settings.text("disclosure", IntervalPrompt.descriptors) == "blind"
            if blind { return PromptDisplay(title: "Listen", detail: nil, tab: nil) }
            return PromptDisplay(title: plan.target.answerLabel + (ascending ? " up" : " down"),
                                 detail: plan.referencePitch.map { "from " + $0.name }, tab: nil)
        case .phrase(let phrase):
            let heard = type(of: motif.prompt).kind == NotationPrompt.kind
                && settings.text("disclosure", NotationPrompt.descriptors) == "heard"
            if heard { return PromptDisplay(title: "Listen", detail: nil, tab: nil) }
            return PromptDisplay(title: motif.name, detail: nil, tab: Tab.lines(phrase, instrument: instrument))
        case .chord(let chord):
            let listen = motif.response.provides.contains(.choicePerformance)
            return PromptDisplay(title: listen ? "Listen" : chord.symbol, detail: nil, tab: nil)
        case .clip(let clip):
            return PromptDisplay(title: clip.media.displayName,
                                 detail: plan.passKind == .silent ? "silent pass" : "audible pass", tab: nil)
        }
    }
}

public enum SessionText {
    public static func progress(_ progress: VisitProgress, now: Double) -> String {
        switch progress {
        case .laps(let current, let total):
            return "Lap \(current) of \(total)"
        case .time(let startedAt, let limitSeconds):
            return clock(max(0, now - startedAt)) + " of " + clock(limitSeconds)
        }
    }

    public static func feedback(_ feedback: AttemptFeedback) -> String {
        var text: String
        if let grade = feedback.selfGrade {
            text = grade == .pass ? "graded good" : "graded again"
        } else if let result = feedback.result {
            if let score = result.score {
                let points = "\(Int(score.rounded())) points"
                switch result.verdict {
                case .pass?: text = "pass  " + points
                case .fail?: text = "fail  " + points
                case nil: text = points
                }
            } else {
                text = "no points"
            }
        } else {
            return "tap good or again"
        }
        if !feedback.plan.buttons.isEmpty {
            text += "  answer: " + feedback.plan.acceptedLabels.joined(separator: ", ")
        }
        return text
    }

    public static func issue(_ issue: ValidationIssue) -> String {
        switch issue {
        case .missing(let capability, let neededBy):
            return "The \(neededBy) part needs \(capabilityText(capability))."
        case .emptyPool:
            return "The pool has no items."
        case .timeBaseMismatch:
            return "The time base and the targets do not fit: clips need a clip time base."
        case .rampAboveLimit(let end):
            return "The ramp ends at \(number(end)), above the limit."
        case .phraseTooLong(let count):
            return "A phrase has \(count) notes. The limit is \(Phrase.maximumNotes)."
        case .settingOutOfRange(let kind, let key):
            return "The setting \(key) of \(kind) is out of range."
        }
    }

    public static func streakNote(_ summary: RunSummary) -> String? {
        if summary.streakEligible { return nil }
        if summary.status != .finished { return "The run did not finish." }
        return "An attempt had no note or no answer."
    }

    public static func value(_ timeBase: TimeBase) -> String {
        switch timeBase {
        case .metered(let tempo, _, _, _):
            return number(tempo) + " bpm"
        case .clip(let speed, _, _, _):
            return String(format: "%.1f", speed) + "x"
        case .free(let timeoutSeconds, _, _):
            return number(timeoutSeconds) + " s"
        }
    }

    public static func end(_ motif: PracticeModel.Motif) -> String {
        let progression = type(of: motif.progression).kind
        if progression == ScheduledRamp.kind || progression == CheckedRamp.kind { return "ramp" }
        let settings = motif.endCondition.settings
        if type(of: motif.endCondition).kind == LapCount.kind {
            return "\(settings.integer("laps", LapCount.descriptors)) laps"
        }
        return clock(settings.number("seconds", PracticeModel.Duration.descriptors))
    }

    private static func clock(_ seconds: Double) -> String {
        let whole = Int(max(0, seconds).rounded(.down))
        return "\(whole / 60):" + String(format: "%02d", whole % 60)
    }

    private static func number(_ value: Double) -> String {
        value == value.rounded() ? String(Int(value)) : String(format: "%.1f", value)
    }

    private static func capabilityText(_ capability: Capability) -> String {
        switch capability {
        case .verdict: return "an evaluator that passes or fails"
        case .notesPerformance: return "a response that plays notes"
        case .choicePerformance: return "a response that picks an answer"
        case .singleNoteTargets: return "single-note targets"
        case .twoOrMoreLabels: return "two or more different answers"
        case .rampableTimeBase: return "a metered or clip time base"
        case .promptEndsBeforeAnswer: return "a prompt that ends before the answer"
        case .beatSync: return "a source that can follow the beat"
        case .audibleDuringAnswer: return "audio during the answer"
        }
    }
}
