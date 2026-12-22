import Foundation
import MusicCore

public struct MotifRecord: Equatable, Codable, Sendable {
    public let id: UUID
    public let name: String
    public let timeBase: TimeBase
    public let prompt, response, evaluator, progression, endCondition, selector: PartBox
    public let pool: Pool

    public init(_ motif: Motif) {
        self.id = motif.id
        self.name = motif.name
        self.timeBase = motif.timeBase
        self.prompt = motif.prompt.box
        self.response = motif.response.box
        self.evaluator = motif.evaluator.box
        self.progression = motif.progression.box
        self.endCondition = motif.endCondition.box
        self.selector = motif.selector.box
        self.pool = motif.pool
    }

    public func motif(registry: PartRegistry, id: UUID, contentVersion: Int) throws -> Motif {
        Motif(
            id: id, name: name, contentVersion: contentVersion, timeBase: timeBase,
            prompt: try registry.prompt(prompt), response: try registry.response(response),
            evaluator: try registry.evaluator(evaluator), progression: try registry.progression(progression),
            endCondition: try registry.endCondition(endCondition), selector: try registry.selector(selector),
            pool: pool)
    }
}

public struct SeedDocument: Equatable, Codable, Sendable {
    public let formatVersion: Int
    public let routine: Routine
    public let motifs: [MotifRecord]
    public let customChordQualities: [ChordQuality]

    public init(formatVersion: Int, routine: Routine, motifs: [MotifRecord], customChordQualities: [ChordQuality]) {
        self.formatVersion = formatVersion
        self.routine = routine
        self.motifs = motifs
        self.customChordQualities = customChordQualities
    }
}

public enum SeedError: Error, Equatable {
    case notASeed
    case newerFormat(Int)
    case unknownPart(String)
    case tooLarge(characters: Int, largestMotif: String)
    case missingMotif(UUID)
}

public struct SeedImport: Sendable {
    public let routine: Routine
    public let motifs: [Motif]
    public let customChordQualities: [ChordQuality]
    public let issues: [UUID: [ValidationIssue]]      // by new motif id. Empty arrays are left out.

    public init(routine: Routine, motifs: [Motif], customChordQualities: [ChordQuality], issues: [UUID: [ValidationIssue]]) {
        self.routine = routine
        self.motifs = motifs
        self.customChordQualities = customChordQualities
        self.issues = issues
    }
}

public struct SeedCodec: Sendable {
    public static let formatVersion: Int = 1
    public static let prefix: String = "MT1."

    private struct VersionProbe: Decodable { let formatVersion: Int }

    private let registry: PartRegistry
    private let maximumCharacters: Int

    public init(registry: PartRegistry, maximumCharacters: Int = 20_000) {
        self.registry = registry
        self.maximumCharacters = maximumCharacters
    }

    // MARK: encode

    public func encode(routine: Routine, library: MotifLibrary) throws -> String {
        var used: [Motif] = []
        var seen = Set<UUID>()
        for slot in routine.slots where !seen.contains(slot.motifID) {
            guard let motif = library.motifs[slot.motifID] else { throw SeedError.missingMotif(slot.motifID) }
            seen.insert(slot.motifID)
            used.append(motif)
        }

        var qualities: [ChordQuality] = []
        for motif in used {
            for target in motif.pool.targets {
                if case .chord(let chord) = target, chord.quality.isCustom, !qualities.contains(chord.quality) {
                    qualities.append(chord.quality)
                }
            }
        }

        let records = used.map { MotifRecord($0) }
        let document = SeedDocument(formatVersion: SeedCodec.formatVersion, routine: routine,
                                    motifs: records, customChordQualities: qualities)
        let seed = try pack(document)
        if seed.count > maximumCharacters {
            let encoder = Self.makeEncoder()
            var largestName = ""
            var largestSize = -1
            for record in records {
                let size = (try? encoder.encode(record).count) ?? 0
                if size > largestSize {
                    largestSize = size
                    largestName = record.name
                }
            }
            throw SeedError.tooLarge(characters: seed.count, largestMotif: largestName)
        }
        return seed
    }

    // MARK: decode

    public func decode(_ seed: String, newID: () -> UUID = { UUID() }) throws -> SeedImport {
        let document = try unpack(seed)
        guard (1...Routine.maximumLaps).contains(document.routine.laps), !document.routine.slots.isEmpty else {
            throw SeedError.notASeed
        }

        var idMap: [UUID: UUID] = [:]
        var motifs: [Motif] = []
        var mediaMap: [UUID: UUID] = [:]
        for record in document.motifs {
            let freshID = newID()
            var motif: Motif
            do {
                motif = try record.motif(registry: registry, id: freshID, contentVersion: 1)
            } catch RegistryError.unknownPart(let kind) {
                throw SeedError.unknownPart(kind)
            } catch {
                throw SeedError.notASeed
            }
            let targets: [Target] = motif.pool.targets.map { target in
                guard case .clip(let clip) = target,
                      clip.media.source == .localFile || clip.media.source == .recordedTake else { return target }
                let mediaID: UUID
                if let known = mediaMap[clip.media.id] {
                    mediaID = known
                } else {
                    mediaID = newID()
                    mediaMap[clip.media.id] = mediaID
                }
                let media = MediaRef(id: mediaID, source: clip.media.source, displayName: clip.media.displayName,
                                     durationSeconds: clip.media.durationSeconds, youTubeID: clip.media.youTubeID)
                return .clip(ClipTarget(media: media, start: clip.start, end: clip.end))
            }
            motif.pool = Pool(targets: targets, transposition: motif.pool.transposition, inversions: motif.pool.inversions)
            idMap[record.id] = freshID
            motifs.append(motif)
        }

        var slots: [Slot] = []
        for slot in document.routine.slots {
            guard let motifID = idMap[slot.motifID] else { throw SeedError.missingMotif(slot.motifID) }
            slots.append(Slot(id: newID(), motifID: motifID, baseValue: slot.baseValue,
                              progression: slot.progression, endCondition: slot.endCondition))
        }
        let routine = Routine(id: newID(), name: document.routine.name, instrument: document.routine.instrument,
                              laps: document.routine.laps, slots: slots)

        var table: [UUID: Motif] = [:]
        for motif in motifs { table[motif.id] = motif }
        let library = MotifLibrary(motifs: table)
        var issues: [UUID: [ValidationIssue]] = [:]
        for slot in routine.slots {
            let effective: Motif
            do {
                effective = try routine.effectiveMotif(for: slot, library: library, registry: registry)
            } catch RegistryError.unknownPart(let kind) {
                throw SeedError.unknownPart(kind)
            } catch {
                throw SeedError.notASeed
            }
            let found = MotifValidator.validate(effective, instrument: routine.instrument,
                                                media: Self.mediaCapabilities(of: effective))
            for issue in found where !(issues[slot.motifID] ?? []).contains(issue) {
                issues[slot.motifID, default: []].append(issue)
            }
        }

        return SeedImport(routine: routine, motifs: motifs,
                          customChordQualities: document.customChordQualities, issues: issues)
    }

    /// The capabilities that every clip target of the motif has. [] for a motif with no clip target.
    private static func mediaCapabilities(of motif: Motif) -> Set<MediaCapability> {
        var result: Set<MediaCapability>? = nil
        for target in motif.pool.targets {
            guard case .clip(let clip) = target else { continue }
            let capabilities: Set<MediaCapability>
            switch clip.media.source {
            case .localFile, .recordedTake: capabilities = Set(MediaCapability.allCases)
            case .youTube: capabilities = [.silentPass]
            }
            if let known = result {
                result = known.intersection(capabilities)
            } else {
                result = capabilities
            }
        }
        return result ?? []
    }

    // MARK: pack and unpack

    private static func makeEncoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }

    public func pack(_ document: SeedDocument) throws -> String {
        let json = try Self.makeEncoder().encode(document)
        let compressed = try (json as NSData).compressed(using: .zlib) as Data
        let text = compressed.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        return SeedCodec.prefix + text
    }

    public func unpack(_ seed: String) throws -> SeedDocument {
        let trimmed = seed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count <= maximumCharacters else { throw SeedError.notASeed }
        guard trimmed.hasPrefix(SeedCodec.prefix) else { throw SeedError.notASeed }
        var body = String(trimmed.dropFirst(SeedCodec.prefix.count))
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        while body.count % 4 != 0 { body += "=" }
        guard let compressed = Data(base64Encoded: body), !compressed.isEmpty else { throw SeedError.notASeed }

        let json: Data
        do {
            json = try (compressed as NSData).decompressed(using: .zlib) as Data
        } catch {
            throw SeedError.notASeed
        }

        let decoder = JSONDecoder()
        let probe: VersionProbe
        do {
            probe = try decoder.decode(VersionProbe.self, from: json)
        } catch {
            throw SeedError.notASeed
        }
        if probe.formatVersion > SeedCodec.formatVersion { throw SeedError.newerFormat(probe.formatVersion) }
        do {
            return try decoder.decode(SeedDocument.self, from: json)
        } catch {
            throw SeedError.notASeed
        }
    }
}
