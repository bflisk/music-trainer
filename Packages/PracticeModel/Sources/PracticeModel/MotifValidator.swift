import Foundation
import MusicCore

public enum ValidationIssue: Equatable, Sendable {
    case missing(Capability, neededBy: String)        // neededBy = the kind of the part
    case emptyPool
    case timeBaseMismatch                             // clip time base without clip targets, or the reverse
    case rampAboveLimit(Double)
    case phraseTooLong(Int)
    case settingOutOfRange(kind: String, key: String)
}

public enum MotifValidator {
    private struct PartInfo {
        let kind: String
        let requires: Set<Capability>
        let provides: Set<Capability>
        let descriptors: [SettingDescriptor]
        let settings: Settings
    }

    private static func info(_ part: any MotifPart) -> PartInfo {
        let partType = type(of: part)
        return PartInfo(kind: partType.kind, requires: part.requires, provides: part.provides,
                        descriptors: partType.descriptors, settings: part.settings)
    }

    private static func parts(of motif: Motif) -> [PartInfo] {
        [info(motif.prompt), info(motif.response), info(motif.evaluator),
         info(motif.progression), info(motif.endCondition), info(motif.selector)]
    }

    private static func isRamp(kind: String) -> Bool {
        kind == ScheduledRamp.kind || kind == CheckedRamp.kind
    }

    /// `media` holds the capabilities of the media source of the motif. Pass [] for a motif with no clip.
    public static func validate(_ motif: Motif, instrument: Instrument, media: Set<MediaCapability>) -> [ValidationIssue] {
        let expansion = motif.pool.expanded(for: instrument)
        if expansion.items.isEmpty { return [.emptyPool] }

        var issues: [ValidationIssue] = []

        let timeBaseIsClip = motif.timeBase.kind == .clip
        let everyItemIsClip = expansion.items.allSatisfy { $0.target.isClip }
        if timeBaseIsClip != everyItemIsClip { issues.append(.timeBaseMismatch) }

        let partInfos = parts(of: motif)
        let available = provided(by: motif, instrument: instrument, media: media)
        for part in partInfos {
            for capability in Capability.allCases where part.requires.contains(capability) && !available.contains(capability) {
                issues.append(.missing(capability, neededBy: part.kind))
            }
        }

        if case .clip(_, let bpm, _, _) = motif.timeBase, bpm != nil, !available.contains(.beatSync) {
            issues.append(.missing(.beatSync, neededBy: ClipPrompt.kind))
        }

        let rampLimit: Double?
        switch motif.timeBase.kind {
        case .metered: rampLimit = TimeBase.maximumRampTempo
        case .clip: rampLimit = TimeBase.maximumClipSpeed
        case .free: rampLimit = nil
        }
        if let limit = rampLimit {
            let progressionInfo = info(motif.progression)
            if isRamp(kind: progressionInfo.kind) {
                let span = progressionInfo.settings.number("span", progressionInfo.descriptors)
                let end = motif.timeBase.baseValue + span
                if end > limit { issues.append(.rampAboveLimit(end)) }
            }
        }

        for target in motif.pool.targets {
            if case .phrase(let phrase) = target, phrase.notes.count > Phrase.maximumNotes {
                issues.append(.phraseTooLong(phrase.notes.count))
                break
            }
        }

        for part in partInfos {
            for key in part.settings.values.keys.sorted() {
                guard let value = part.settings.values[key],
                      let descriptor = part.descriptors.first(where: { $0.key == key }) else { continue }
                if !descriptor.advanced.allows(value) {
                    issues.append(.settingOutOfRange(kind: part.kind, key: key))
                }
            }
        }

        let timeBaseValues = motif.timeBase.settingValues
        for descriptor in TimeBase.descriptors(for: motif.timeBase.kind) {
            guard let value = timeBaseValues[descriptor.key] else { continue }
            if !descriptor.advanced.allows(value) {
                issues.append(.settingOutOfRange(kind: "timeBase", key: descriptor.key))
            }
        }
        for key in motif.timeBase.options.values.keys.sorted() {
            guard let value = motif.timeBase.options.values[key],
                  let descriptor = TimeBase.meteredOptions.first(where: { $0.key == key }) else { continue }
            if !descriptor.advanced.allows(value) {
                issues.append(.settingOutOfRange(kind: "timeBase", key: key))
            }
        }
        return issues
    }

    public static func provided(by motif: Motif, instrument: Instrument, media: Set<MediaCapability>) -> Set<Capability> {
        var result = Set<Capability>()
        for part in parts(of: motif) { result.formUnion(part.provides) }

        let expansion = motif.pool.expanded(for: instrument)
        if !expansion.items.isEmpty && expansion.items.allSatisfy({ $0.target.isSingleNote }) {
            result.insert(.singleNoteTargets)
        }
        if expansion.labels.count >= 2 { result.insert(.twoOrMoreLabels) }
        if motif.timeBase.kind != .free { result.insert(.rampableTimeBase) }
        switch motif.timeBase.kind {
        case .metered:
            result.insert(.beatSync)
        case .clip:
            if media.contains(.beatSync) { result.insert(.beatSync) }
        case .free:
            break
        }
        return result
    }
}
