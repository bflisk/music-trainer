# Plan 1: MusicCore and PracticeModel Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking. The Orchestrator Instructions of `2026-11-30-slice-1-detection-probe.md` replace every "run the test" step of that skill, because this machine has no Swift compiler.

**Goal:** Build the two packages that hold the music types and the full routine definition: motifs made of interchangeable parts, the validator, and the seed.

**Architecture:** `MusicCore` holds pitch, instrument, catalog, and chord types. `PracticeModel` holds the `Motif` class of the design: five part protocols plus a selector, each part a small type that stores its config in one settings bag. Both packages import only Foundation and contain no audio, UI, or storage code.

**Tech Stack:** Swift 5.9 in Swift 5 language mode, XCTest, Swift Package Manager, iOS 17, macOS 13.

**Spec:** `docs/superpowers/specs/2026-12-22-motif-architecture-design.md` (the "design"). It adds to `docs/superpowers/specs/2026-11-19-music-trainer-design.md` (the "main spec"). Read the design before any task.

## Plan Series

The design covers the whole app except YouTube. One plan for all of it is too large to review. The build is a series of plans in dependency order. Each plan ends with passing tests.

| Plan | Packages | Content |
|---|---|---|
| 1 (this plan) | `MusicCore`, `PracticeModel` | Definition layer, validator, seed |
| 2 | `PracticeEngine` | `Clock`, `Transport`, `RoutineRunner`, the detector, choice, and improv evaluators, scoring, the mic rule, presets, the rhythm grid of the main spec |
| 3 | `PracticeStore` | Records, streak, trends, `ItemStats` adapter, persistence |
| 4 | `App` | Views, builder form, mic, audio playback, media library, the `DetectorKit` adapter |
| 5 (later slice) | `App` | `YouTubeSource` |

Plans 2 to 4 are written after Gate A of this plan passes, because they use the compiled interfaces of this plan.

## Global Constraints

- No Swift toolchain exists on this machine. Do not install one. Do not try to compile or run Swift here.
- `MusicCore` and `PracticeModel` import only `Foundation`. Their tests import only `XCTest` and the package under test. `PracticeModel` also imports `MusicCore`.
- `MusicCore` has no package dependencies. `PracticeModel` depends only on `MusicCore`. Neither package depends on `DetectorKit`.
- Minimum version: iOS 17 and macOS 13. Swift 5 language mode in every target. Do not use Swift 6 strict concurrency features.
- Every public struct has an explicit `public init` that takes all stored properties in declaration order.
- Every number that the design or the main spec names is a default value of a `SettingDescriptor` or a static constant. No task hardcodes such a number in logic.
- Note names use sharps only: `C C# D D# E F F# G G# A A# B`.
- A definition type never changes during a run. Run state is a separate struct that the caller owns.
- An implementer changes only the files in its task. An implementer does not commit.
- Shell scripts use LF line endings.

## Decisions Made in This Plan

The design left these points open. The plan decides them. The owner can change them.

- **Pitch type.** `MusicCore` defines `Pitch`. `DetectorKit` keeps its own `Note`. The adapter in Plan 4 converts by MIDI number. Neither package depends on the other.
- **A part stores its config in a settings bag.** Each part has `settings: Settings`, a dictionary from key to value, and typed read accessors. The descriptors of the part describe each key. This gives one encoding for every part: a kind string and the bag.
- **The registry.** `PartRegistry` maps a kind string to a part type. The seed codec uses it. A later package registers its own parts.
- **`Target` is an enum with five cases.** It must be `Hashable` and `Codable` in pools and seeds. A new target kind is one new case. This is the one place where the plan uses a closed set and not a protocol.
- **`Selector` is a sixth registered part.** The design lists it next to the pool.
- **`Progression` has two calls,** `next` and `record`, with a state struct that the caller owns.
- **Ramps start at the base value of the motif.** The base value is the tempo of a `Metered` motif or the speed of a `Clip` motif. A ramp stores `end` and `step`.
- **Weight formula.** The weight of an item is `1 + 2 × (failures ÷ graded attempts)` over its last 20 verdicts. An item with no verdict has the weight 3.
- **Seed encoding.** JSON with sorted keys, compressed with zlib, in base64url with no padding, after the prefix `MT1.`. The maximum seed size is 20,000 characters.
- **Evaluators in this plan.** Only `NoEvaluator` and `SelfEvaluator`. The other three are in Plan 2, as the package table of the design says.
- **`Metered` in this plan.** It holds the tempo and the time signature. The rhythm pattern, swing, click pattern, and gap click of the main spec are added in Plan 2 with the grid that uses them.

## Review Focus

Each line names an input that the design does not mention. The owning task has a test for it.

1. **A slot that refers to a motif that the user erased.** `effectiveMotif` must throw `missingMotif`. It must not crash. Test in Task 12.
2. **A pool with one item and "exclude the previous pick" on.** The selector must return that item, not loop. Test in Task 9.
3. **A ramp with a step of 0, or an end less than the start.** `values` must return the base value only. Test in Task 10.
4. **A seed that is cut off, has spaces around it, or is not a seed.** The codec must accept surrounding white space and throw `notASeed` for the rest. Test in Task 14.
5. **A transposition that moves every phrase outside the range of the instrument.** The pool must record each skip, and the validator must report an empty pool. Tests in Task 8 and Task 13.

---

## Orchestrator Instructions

The Orchestrator Instructions of `2026-11-30-slice-1-detection-probe.md` apply: the brief for each implementer, the cycle for each task, the gate steps on the Mac, the fix loop, and the stop rules. These points replace the matching points there.

- **Branch.** Create `practice-model` from `slice-1-detection-probe`.
- **Commit message.** `feat(model): task N <name>`.
- **Models.** Every implementer and every reviewer: `sonnet`. The owner set `sonnet` as the maximum for subagents on 2026-12-22.

| Wave | Tasks | Then |
|---|---|---|
| 1 | 1 | |
| 2 | 2, 3, 5 | **Gate 0** |
| 3 | 4, 6, 7 | |
| 4 | 8, 10, 11 | |
| 5 | 9 | |
| 6 | 12 | |
| 7 | 13 | |
| 8 | 14 | **Gate A** |

- **Gate 0.** Pass: `core-test.log` and `model-test.log` show that the tests of Tasks 1, 2, 3, and 5 pass. `kit-test.log` is read but does not block this plan. No `build-logs` exist in the repository today, so Gate 0 is also the first compile of the Slice 1 code. Report the state of `kit-test.log` and `app-build.log` to the owner.
- **Gate A.** Pass: every test of `MusicCore` and `PracticeModel` passes.

Every task uses the same five steps. They are written once here and each task lists only its content.

- [ ] Step 1: Write the tests of the task.
- [ ] Step 2: Write the code to the signatures of the task.
- [ ] Step 3: Trace each assertion by hand against the code. Report each assertion that you cannot confirm.
- [ ] Step 4: Static review by a fresh reviewer.
- [ ] Step 5: The orchestrator commits the files of the task.

---

## File Structure

```
build.sh                                   add two test runs (Task 1)
Packages/MusicCore/
  Package.swift
  Sources/MusicCore/
    Pitch.swift                            Pitch, PitchRange
    Instrument.swift                       Instrument, FretPosition
    Catalog.swift                          CatalogRow, Catalog, Family, the three row types
    BuiltInCatalogs.swift                  the shipped rows
    Chord.swift                            Chord, ChordMatcher
  Tests/MusicCoreTests/                    one test file per source file
Packages/PracticeModel/
  Package.swift
  Sources/PracticeModel/
    Settings.swift                         SettingValue, Constraint, SettingDescriptor, Settings, Mode, EditState
    Results.swift                          Verdict, PlayedNote, Performance, Measurement, AttemptResult, GradeContext
    Parts.swift                            Capability, MediaCapability, MotifPart, the six part protocols, PartBox, PartRegistry
    TimeBase.swift                         TimeBase, TimeBaseKind
    Target.swift                           Target, Phrase, PhraseNote, MediaRef, ClipTarget
    Pool.swift                             Pool, PoolItem, PoolExpansion
    Selectors.swift                        RandomSource, ItemStats, SelectorState, three selectors
    Progressions.swift                     Step, ProgressionState, FixedTempo, ScheduledRamp, CheckedRamp
    EndConditions.swift                    MotifProgress, LapCount, Duration
    StandardParts.swift                    five prompts, three responses, NoEvaluator, SelfEvaluator, PartRegistry.standard
    Motif.swift                            Motif, MotifLibrary
    Routine.swift                          Slot, Routine, effectiveMotif
    MotifValidator.swift                   ValidationIssue, MotifValidator
    SeedCodec.swift                        SeedDocument, SeedError, SeedImport, SeedCodec
  Tests/PracticeModelTests/                one test file per source file, plus TestSupport.swift
```

---

### Task 1: Scaffold and Pitch

**Files:**
- Create: `Packages/MusicCore/Package.swift`, `Packages/MusicCore/Sources/MusicCore/Pitch.swift`, `Packages/MusicCore/Tests/MusicCoreTests/PitchTests.swift`
- Create: `Packages/PracticeModel/Package.swift`, `Packages/PracticeModel/Sources/PracticeModel/Placeholder.swift`, `Packages/PracticeModel/Tests/PracticeModelTests/PlaceholderTests.swift`
- Modify: `build.sh`

**Interfaces — Produces:**

```swift
public struct Pitch: Hashable, Comparable, Codable, Sendable {
    public let midi: Int
    public static let pitchClassNames: [String]      // "C" ... "B", sharps only
    public init(midi: Int)
    public init?(name: String)                       // "E2", "G#3". nil for anything else
    public var pitchClass: Int                       // 0...11, correct for negative midi
    public var octave: Int                           // midi 60 is octave 4
    public var name: String
    public func transposed(by semitones: Int) -> Pitch
}
public struct PitchRange: Equatable, Codable, Sendable {
    public let low: Pitch
    public let high: Pitch
    public init(low: Pitch, high: Pitch)
    public func contains(_ pitch: Pitch) -> Bool     // inclusive
}
```

**Package files.** Copy the form of `Packages/DetectorKit/Package.swift`. `PracticeModel` adds `dependencies: [.package(path: "../MusicCore")]` and the target dependency `"MusicCore"`. `Placeholder.swift` holds `import MusicCore` and one internal constant, so that the package compiles at Gate 0. Task 5 erases the two placeholder files.

**`build.sh`.** After the `kit-test.log` block, add the same block for `Packages/MusicCore` to `build-logs/core-test.log` and for `Packages/PracticeModel` to `build-logs/model-test.log`. Add both logs to the final `tail` line.

**Tests (`PitchTests`):**

```swift
func testNameParsing() {
    XCTAssertEqual(Pitch(name: "E2")?.midi, 40)
    XCTAssertEqual(Pitch(name: "G#3")?.midi, 56)
    XCTAssertNil(Pitch(name: "Eb2"))
    XCTAssertNil(Pitch(name: "H2"))
    XCTAssertNil(Pitch(name: "E"))
}
func testNameAndOctave() {
    XCTAssertEqual(Pitch(midi: 88).name, "E6")
    XCTAssertEqual(Pitch(midi: 60).octave, 4)
    XCTAssertEqual(Pitch(midi: -1).pitchClass, 11)
}
func testRangeIsInclusive() {
    let r = PitchRange(low: Pitch(midi: 40), high: Pitch(midi: 88))
    XCTAssertTrue(r.contains(Pitch(midi: 40)))
    XCTAssertTrue(r.contains(Pitch(midi: 88)))
    XCTAssertFalse(r.contains(Pitch(midi: 39)))
}
```

---

### Task 2: Instrument

**Files:**
- Create: `Packages/MusicCore/Sources/MusicCore/Instrument.swift`, `Packages/MusicCore/Tests/MusicCoreTests/InstrumentTests.swift`

**Interfaces — Consumes:** `Pitch`, `PitchRange` (Task 1).

**Interfaces — Produces:**

```swift
public struct FretPosition: Hashable, Codable, Sendable {
    public let string: Int          // 0 = lowest string
    public let fret: Int
    public init(string: Int, fret: Int)
}
public struct Instrument: Equatable, Codable, Sendable {
    public let name: String
    public let openStrings: [Pitch]         // lowest string first, before transposition
    public let fretCount: Int
    public let transposeSemitones: Int      // the routine tuning of the main spec
    public let referenceHz: Double
    public init(name: String, openStrings: [Pitch], fretCount: Int, transposeSemitones: Int, referenceHz: Double)
    public var soundingOpenStrings: [Pitch] // openStrings shifted by transposeSemitones
    public var range: PitchRange            // lowest sounding open string ... highest sounding open string + fretCount
    public func positions(for pitch: Pitch) -> [FretPosition]   // ordered by string, empty if none
    public static let guitar6: Instrument   // "Guitar", midi 40 45 50 55 59 64, 24 frets, 0 semitones, 440 Hz
}
```

**Tests (`InstrumentTests`):**

```swift
func testGuitarRangeIsE2ToE6() {
    XCTAssertEqual(Instrument.guitar6.range, PitchRange(low: Pitch(midi: 40), high: Pitch(midi: 88)))
}
func testPositionsOfE4() {
    let p = Instrument.guitar6.positions(for: Pitch(midi: 64))
    XCTAssertEqual(p, [FretPosition(string: 0, fret: 24), FretPosition(string: 1, fret: 19),
                       FretPosition(string: 2, fret: 14), FretPosition(string: 3, fret: 9),
                       FretPosition(string: 4, fret: 5), FretPosition(string: 5, fret: 0)])
}
func testPitchOutsideRangeHasNoPosition() {
    XCTAssertTrue(Instrument.guitar6.positions(for: Pitch(midi: 39)).isEmpty)
}
func testTransposedTuningMovesRange() {
    let g = Instrument.guitar6
    let down = Instrument(name: "Eb", openStrings: g.openStrings, fretCount: 24, transposeSemitones: -1, referenceHz: 440)
    XCTAssertEqual(down.range.low, Pitch(midi: 39))
    XCTAssertEqual(down.positions(for: Pitch(midi: 39)), [FretPosition(string: 0, fret: 0)])
}
func testInstrumentWithNoStringsHasEmptyPositions() {
    let none = Instrument(name: "x", openStrings: [], fretCount: 0, transposeSemitones: 0, referenceHz: 440)
    XCTAssertTrue(none.positions(for: Pitch(midi: 60)).isEmpty)
}
```

`range` of an instrument with no strings is `PitchRange(low: Pitch(midi: 0), high: Pitch(midi: 0))`.

---

### Task 3: Catalogs

**Files:**
- Create: `Packages/MusicCore/Sources/MusicCore/Catalog.swift`, `Packages/MusicCore/Sources/MusicCore/BuiltInCatalogs.swift`, `Packages/MusicCore/Tests/MusicCoreTests/CatalogTests.swift`

**Interfaces — Produces:**

```swift
public protocol CatalogRow: Hashable, Codable, Sendable {
    var id: String { get }
    var name: String { get }
}
public enum Family: String, Codable, Sendable, CaseIterable { case triad, suspended, sixth, seventh, extended, custom }
public struct ChordQuality: CatalogRow {
    public let id: String
    public let name: String          // suffix after the root, "" for major: "", "m", "maj7"
    public let intervals: [Int]      // semitones from the root, first is 0, ascending
    public let family: Family
    public let isCustom: Bool
    public init(id: String, name: String, intervals: [Int], family: Family, isCustom: Bool)
    public var pitchClassSet: Set<Int>   // intervals modulo 12
}
public struct IntervalQuality: CatalogRow {
    public let id: String
    public let name: String
    public let semitones: Int
    public init(id: String, name: String, semitones: Int)
}
public struct ScaleQuality: CatalogRow {
    public let id: String
    public let name: String
    public let intervals: [Int]
    public init(id: String, name: String, intervals: [Int])
}
public enum CatalogError: Error, Equatable { case duplicateID(String), emptyIntervals, firstIntervalNotZero }
public struct Catalog<Row: CatalogRow>: Equatable, Codable, Sendable {
    public private(set) var rows: [Row]
    public init(rows: [Row])
    public func row(id: String) -> Row?
    public mutating func add(_ row: Row) throws      // duplicateID
}
public extension Catalog where Row == ChordQuality {
    func rows(in family: Family) -> [ChordQuality]
    mutating func addCustom(id: String, name: String, intervals: [Int]) throws   // family .custom, isCustom true
}
public enum BuiltInCatalogs {
    public static let chordQualities: Catalog<ChordQuality>
    public static let intervals: Catalog<IntervalQuality>
    public static let scales: Catalog<ScaleQuality>
}
```

**Built-in rows.** `id` equals the text in the first column.

| Chord id | name | intervals | family |
|---|---|---|---|
| `maj` | `` | 0 4 7 | triad |
| `min` | `m` | 0 3 7 | triad |
| `dim` | `dim` | 0 3 6 | triad |
| `aug` | `aug` | 0 4 8 | triad |
| `sus2` | `sus2` | 0 2 7 | suspended |
| `sus4` | `sus4` | 0 5 7 | suspended |
| `6` | `6` | 0 4 7 9 | sixth |
| `m6` | `m6` | 0 3 7 9 | sixth |
| `6/9` | `6/9` | 0 4 7 9 14 | sixth |
| `maj7` | `maj7` | 0 4 7 11 | seventh |
| `7` | `7` | 0 4 7 10 | seventh |
| `m7` | `m7` | 0 3 7 10 | seventh |
| `m7b5` | `m7b5` | 0 3 6 10 | seventh |
| `dim7` | `dim7` | 0 3 6 9 | seventh |
| `mMaj7` | `mMaj7` | 0 3 7 11 | seventh |
| `9` | `9` | 0 4 7 10 14 | extended |
| `maj9` | `maj9` | 0 4 7 11 14 | extended |
| `m9` | `m9` | 0 3 7 10 14 | extended |

Intervals: 12 rows, semitones 1 to 12, ids and names `m2 M2 m3 M3 P4 TT P5 m6 M6 m7 M7 P8`.

Scales: `ionian` 0 2 4 5 7 9 11, `dorian` 0 2 3 5 7 9 10, `phrygian` 0 1 3 5 7 8 10, `lydian` 0 2 4 6 7 9 11, `mixolydian` 0 2 4 5 7 9 10, `aeolian` 0 2 3 5 7 8 10, `locrian` 0 1 3 5 6 8 10, `majorPentatonic` 0 2 4 7 9, `minorPentatonic` 0 3 5 7 10, `blues` 0 3 5 6 7 10. The name equals the id.

**Tests (`CatalogTests`):**

```swift
func testBuiltInCounts() {
    XCTAssertEqual(BuiltInCatalogs.chordQualities.rows.count, 18)
    XCTAssertEqual(BuiltInCatalogs.intervals.rows.count, 12)
    XCTAssertEqual(BuiltInCatalogs.scales.rows.count, 10)
}
func testTriadFamily() {
    XCTAssertEqual(BuiltInCatalogs.chordQualities.rows(in: .triad).map { $0.id }, ["maj", "min", "dim", "aug"])
}
func testEveryBuiltInChordStartsAtZeroAndAscends() {
    for q in BuiltInCatalogs.chordQualities.rows {
        XCTAssertEqual(q.intervals.first, 0, q.id)
        XCTAssertEqual(q.intervals, q.intervals.sorted(), q.id)
        XCTAssertFalse(q.isCustom, q.id)
    }
}
func testSixNineFoldsToPitchClasses() {
    XCTAssertEqual(BuiltInCatalogs.chordQualities.row(id: "6/9")?.pitchClassSet, [0, 2, 4, 7, 9])
}
func testAddCustom() throws {
    var c = BuiltInCatalogs.chordQualities
    try c.addCustom(id: "7#9", name: "7#9", intervals: [0, 4, 7, 10, 15])
    XCTAssertEqual(c.row(id: "7#9")?.family, .custom)
    XCTAssertEqual(c.row(id: "7#9")?.isCustom, true)
}
func testAddCustomRejectsBadRows() {
    var c = BuiltInCatalogs.chordQualities
    XCTAssertThrowsError(try c.addCustom(id: "maj", name: "x", intervals: [0, 4])) { XCTAssertEqual($0 as? CatalogError, .duplicateID("maj")) }
    XCTAssertThrowsError(try c.addCustom(id: "a", name: "a", intervals: [])) { XCTAssertEqual($0 as? CatalogError, .emptyIntervals) }
    XCTAssertThrowsError(try c.addCustom(id: "b", name: "b", intervals: [4, 7])) { XCTAssertEqual($0 as? CatalogError, .firstIntervalNotZero) }
}
```

`addCustom` sorts the intervals before it stores them.

---

### Task 4: Chord and ChordMatcher

**Files:**
- Create: `Packages/MusicCore/Sources/MusicCore/Chord.swift`, `Packages/MusicCore/Tests/MusicCoreTests/ChordTests.swift`

**Interfaces — Consumes:** `ChordQuality`, `BuiltInCatalogs` (Task 3), `Pitch.pitchClassNames` (Task 1).

**Interfaces — Produces:**

```swift
public struct Chord: Hashable, Codable, Sendable {
    public let root: Int             // pitch class 0...11
    public let quality: ChordQuality
    public let inversion: Int        // 0 = root position. Taken modulo the number of intervals.
    public init(root: Int, quality: ChordQuality, inversion: Int)
    public var pitchClasses: [Int]   // sounding order from the bass, each 0...11
    public var symbol: String        // "C6", "Am7/C"
    public func transposed(by semitones: Int) -> Chord
    public var inversionCount: Int   // quality.intervals.count
}
public enum ChordMatcher {
    /// Every quality in `among` that, at some root, has exactly the pitch classes in `sounding`.
    /// The order of the result follows `among`.
    public static func matches(sounding: Set<Int>, among: [ChordQuality]) -> [ChordQuality]
}
```

`pitchClasses` rotates the chord tones so that tone number `inversion` is first. `symbol` is the root name plus the quality name, plus `/` and the bass name when the inversion is not 0.

**Tests (`ChordTests`):** `q(_ id:)` is a test helper that returns the built-in row.

```swift
func testInversionGivesSameNotesAsSixthChord() {
    let am7 = Chord(root: 9, quality: q("m7"), inversion: 1)
    let c6 = Chord(root: 0, quality: q("6"), inversion: 0)
    XCTAssertEqual(am7.pitchClasses, [0, 4, 7, 9])
    XCTAssertEqual(c6.pitchClasses, [0, 4, 7, 9])
    XCTAssertEqual(am7.symbol, "Am7/C")
    XCTAssertEqual(c6.symbol, "C6")
}
func testInversionWraps() {
    XCTAssertEqual(Chord(root: 0, quality: q("maj"), inversion: 3).pitchClasses, [0, 4, 7])
}
func testMatcherAcceptsBothNames() {
    XCTAssertEqual(ChordMatcher.matches(sounding: [0, 4, 7, 9], among: [q("6"), q("m7"), q("maj7")]).map { $0.id }, ["6", "m7"])
    XCTAssertEqual(ChordMatcher.matches(sounding: [0, 2, 7], among: [q("sus2"), q("sus4")]).map { $0.id }, ["sus2", "sus4"])
}
func testMatcherSymmetricChordMatchesOnce() {
    XCTAssertEqual(ChordMatcher.matches(sounding: [0, 3, 6, 9], among: [q("dim7"), q("m7b5")]).map { $0.id }, ["dim7"])
}
func testMatcherNoMatch() {
    XCTAssertTrue(ChordMatcher.matches(sounding: [0, 1, 2], among: [q("maj")]).isEmpty)
    XCTAssertTrue(ChordMatcher.matches(sounding: [], among: [q("maj")]).isEmpty)
}
func testTransposeWraps() {
    XCTAssertEqual(Chord(root: 11, quality: q("maj"), inversion: 0).transposed(by: 2).root, 1)
    XCTAssertEqual(Chord(root: 0, quality: q("maj"), inversion: 0).transposed(by: -1).root, 11)
}
```

---

### Task 5: Settings

**Files:**
- Create: `Packages/PracticeModel/Sources/PracticeModel/Settings.swift`, `Packages/PracticeModel/Tests/PracticeModelTests/SettingsTests.swift`
- Delete: `Placeholder.swift`, `PlaceholderTests.swift`

**Interfaces — Produces:**

```swift
public enum SettingValue: Equatable, Hashable, Codable, Sendable { case number(Double), bool(Bool), text(String) }
public struct Constraint: Equatable, Sendable {
    public let range: ClosedRange<Double>?
    public let step: Double?
    public let choices: [SettingValue]?
    public init(range: ClosedRange<Double>?, step: Double?, choices: [SettingValue]?)
    public static let anyBool: Constraint                    // choices [.bool(false), .bool(true)]
    public func allows(_ value: SettingValue) -> Bool
    public func isSubset(of other: Constraint) -> Bool
}
public struct SettingDescriptor: Equatable, Sendable {
    public let key: String
    public let defaultValue: SettingValue
    public let basic: Constraint?          // nil = hidden in basic mode
    public let advanced: Constraint
    public init(key: String, defaultValue: SettingValue, basic: Constraint?, advanced: Constraint)
    public func problems() -> [String]     // empty = the descriptor obeys the rules of the design
    public func editState(value: SettingValue, mode: Mode) -> EditState
}
public enum Mode: String, Codable, Sendable { case basic, advanced }
public enum EditState: Equatable, Sendable { case editable(Constraint), readOnly, hidden }
public struct Settings: Equatable, Hashable, Codable, Sendable {
    public var values: [String: SettingValue]
    public init(values: [String: SettingValue])
    public static let empty: Settings
    public func number(_ key: String, _ descriptors: [SettingDescriptor]) -> Double    // stored value, or the default
    public func bool(_ key: String, _ descriptors: [SettingDescriptor]) -> Bool
    public func text(_ key: String, _ descriptors: [SettingDescriptor]) -> String
    public func setting(_ key: String, _ value: SettingValue) -> Settings               // a copy with one change
}
```

**Rules.**

- `allows`: with `choices`, the value must be in the list. A number must be inside `range`. With `step`, `(value − range.lowerBound) ÷ step` must be a whole number within a tolerance of 1e-6. With no `range`, the step counts from 0. A `bool` or `text` value with no `choices` is allowed.
- `isSubset`: the range lies inside the other range, the step is a whole multiple of the other step within 1e-6, and each choice is in the other choices. A missing field on the other side permits everything for that field. A missing field on this side is a subset only if the other side also has none.
- `problems`: reports "basic is not a subset of advanced" and "default breaks basic" (or "default breaks advanced" when `basic` is nil).
- `editState`: in advanced mode, `.editable(advanced)`. In basic mode with `basic == nil`: `.hidden` if the value equals the default, else `.readOnly`. In basic mode with a basic constraint: `.editable(basic)` if it allows the value, else `.readOnly`.
- The three typed readers return the default of the descriptor when the key is missing or has another type. If no descriptor has the key, they return `0`, `false`, or `""`.

**Tests (`SettingsTests`):**

```swift
let bpm = SettingDescriptor(key: "tempo", defaultValue: .number(120),
    basic: Constraint(range: 40...240, step: 10, choices: nil),
    advanced: Constraint(range: 40...240, step: 0.1, choices: nil))
let pause = SettingDescriptor(key: "pauseSeconds", defaultValue: .number(0.5),
    basic: nil, advanced: Constraint(range: 0...10, step: 0.1, choices: nil))

func testStepAndRange() {
    XCTAssertTrue(bpm.basic!.allows(.number(120)))
    XCTAssertFalse(bpm.basic!.allows(.number(125)))
    XCTAssertTrue(bpm.advanced.allows(.number(120.3)))
    XCTAssertFalse(bpm.advanced.allows(.number(241)))
    XCTAssertFalse(bpm.advanced.allows(.text("x")))
}
func testDescriptorRules() {
    XCTAssertTrue(bpm.problems().isEmpty)
    XCTAssertTrue(pause.problems().isEmpty)
    let bad = SettingDescriptor(key: "k", defaultValue: .number(5),
        basic: Constraint(range: 0...100, step: 10, choices: nil),
        advanced: Constraint(range: 0...50, step: 10, choices: nil))
    XCTAssertEqual(bad.problems().count, 2)
}
func testEditState() {
    XCTAssertEqual(bpm.editState(value: .number(120), mode: .basic), .editable(bpm.basic!))
    XCTAssertEqual(bpm.editState(value: .number(120.3), mode: .basic), .readOnly)
    XCTAssertEqual(bpm.editState(value: .number(120.3), mode: .advanced), .editable(bpm.advanced))
    XCTAssertEqual(pause.editState(value: .number(0.5), mode: .basic), .hidden)
    XCTAssertEqual(pause.editState(value: .number(2), mode: .basic), .readOnly)
}
func testReadersFallBackToDefault() {
    let s = Settings.empty.setting("tempo", .text("wrong type"))
    XCTAssertEqual(s.number("tempo", [bpm]), 120)
    XCTAssertEqual(Settings.empty.number("missing", [bpm]), 0)
}
```

---

### Task 6: Results, capabilities, part protocols, and the registry

**Files:**
- Create: `Packages/PracticeModel/Sources/PracticeModel/Results.swift`, `Packages/PracticeModel/Sources/PracticeModel/Parts.swift`
- Create: `Packages/PracticeModel/Tests/PracticeModelTests/PartsTests.swift`, `Packages/PracticeModel/Tests/PracticeModelTests/TestSupport.swift`

**Interfaces — Consumes:** `Settings`, `SettingDescriptor` (Task 5), `Pitch`, `Instrument` (Tasks 1, 2). `Target`, `TimeBase`, `PoolItem`, `ProgressionState`, `Step`, `MotifProgress`, `SelectorState`, `ItemStats`, and `RandomSource` come from Tasks 7 to 11. Tasks 6 and 7 are in one wave and the later types arrive in Wave 4, so `Parts.swift` compiles only at Gate A.

**Interfaces — Produces (`Results.swift`):**

```swift
public enum Verdict: String, Codable, Sendable { case pass, fail }
public struct PlayedNote: Equatable, Codable, Sendable {
    public let pitch: Pitch            // nearest pitch
    public let centsError: Double      // from that pitch
    public let onsetMs: Double         // from the start of the listening window
    public let endMs: Double?
    public init(pitch: Pitch, centsError: Double, onsetMs: Double, endMs: Double?)
}
public enum Performance: Equatable, Sendable { case notes([PlayedNote]), choice(String), none }   // choice = an answer label
public struct Measurement: Equatable, Codable, Sendable {
    public let targetIndex: Int?       // nil for an extra note
    public let correct: Bool?
    public let centsError: Double?
    public let timingErrorMs: Double?
    public let responseTimeMs: Double?
    public init(targetIndex: Int?, correct: Bool?, centsError: Double?, timingErrorMs: Double?, responseTimeMs: Double?)
}
public struct AttemptResult: Equatable, Codable, Sendable {
    public let verdict: Verdict?       // nil = nobody judged
    public let score: Double?          // nil = this evaluator earns no points
    public let measurements: [Measurement]
    public init(verdict: Verdict?, score: Double?, measurements: [Measurement])
    public static let ungraded: AttemptResult      // nil, nil, []
}
public struct GradeContext: Equatable, Sendable {
    public let timeBase: TimeBase
    public let instrument: Instrument
    public let selfGrade: Verdict?     // the tap of the user, if one arrived
    public init(timeBase: TimeBase, instrument: Instrument, selfGrade: Verdict?)
}
```

**Interfaces — Produces (`Parts.swift`):**

```swift
public enum Capability: String, Codable, Sendable, CaseIterable {
    case verdict                 // the evaluator returns pass or fail
    case notesPerformance        // the response produces .notes
    case choicePerformance       // the response produces .choice
    case singleNoteTargets       // every pool item is a note, an interval, or a phrase
    case twoOrMoreLabels         // the pool has 2 or more distinct answer labels
    case rampableTimeBase        // the time base is metered or clip
    case promptEndsBeforeAnswer  // response time has a start point
    case beatSync                // a click can align to the material
    case audibleDuringAnswer     // app audio plays while the user answers
}
public enum MediaCapability: String, Codable, Sendable, CaseIterable { case fineSpeed, exactLoop, beatSync, silentPass, offline }

public protocol MotifPart: Sendable {
    static var kind: String { get }
    static var descriptors: [SettingDescriptor] { get }
    var settings: Settings { get }
    init(settings: Settings)
    var requires: Set<Capability> { get }
    var provides: Set<Capability> { get }
}
public extension MotifPart {
    var requires: Set<Capability> { [] }
    var provides: Set<Capability> { [] }
    var box: PartBox { PartBox(kind: Self.kind, settings: settings) }
}
public protocol Prompt: MotifPart {}
public protocol Response: MotifPart {}
public protocol Evaluator: MotifPart {
    var earnsPoints: Bool { get }
    func grade(_ performance: Performance, target: Target, context: GradeContext) -> AttemptResult
}
public protocol Progression: MotifPart {
    func begin(base: Double, holdAtEnd: Bool) -> ProgressionState
    func next(_ state: inout ProgressionState) -> Step
    func record(_ result: AttemptResult, state: inout ProgressionState)
}
public protocol EndCondition: MotifPart {
    var isTimeBased: Bool { get }
    func isComplete(_ progress: MotifProgress) -> Bool
}
public protocol Selector: MotifPart {
    func pick(from items: [PoolItem], state: inout SelectorState, stats: ItemStats?, random: inout RandomSource) -> Int?
}

public struct PartBox: Equatable, Hashable, Codable, Sendable {
    public let kind: String
    public let settings: Settings
    public init(kind: String, settings: Settings)
}
public enum PartAxis: String, Sendable, CaseIterable { case prompt, response, evaluator, progression, endCondition, selector }
public enum RegistryError: Error, Equatable { case unknownPart(String), wrongAxis(String), duplicateKind(String) }
public struct PartRegistry: Sendable {
    public init()
    public mutating func register<P: MotifPart>(_ type: P.Type, axis: PartAxis) throws   // duplicateKind
    public func kinds(on axis: PartAxis) -> [String]                                     // in registration order
    public func descriptors(kind: String) -> [SettingDescriptor]?
    public func prompt(_ box: PartBox) throws -> any Prompt
    public func response(_ box: PartBox) throws -> any Response
    public func evaluator(_ box: PartBox) throws -> any Evaluator
    public func progression(_ box: PartBox) throws -> any Progression
    public func endCondition(_ box: PartBox) throws -> any EndCondition
    public func selector(_ box: PartBox) throws -> any Selector
}
```

`random: inout RandomSource` means `inout any RandomSource`. Write it as `inout any RandomSource`.

Each make function throws `unknownPart(kind)` for a kind that is not registered and `wrongAxis(kind)` for a kind on another axis. A kind is unique across all axes.

**`TestSupport.swift`** holds test doubles that later test files use:

```swift
struct FakePrompt: Prompt            // kind "fakePrompt", no descriptors
struct FakeDetectorEvaluator: Evaluator   // kind "fakeDetector", requires [.notesPerformance, .singleNoteTargets],
                                          // provides [.verdict], earnsPoints true, grade returns .ungraded
struct SequenceRandom: RandomSource       // init(_ values: [Double]); returns them in order, then repeats the last
struct TableStats: ItemStats              // init(_ table: [String: [Verdict]])
```

**Tests (`PartsTests`):**

```swift
func testRegistryMakesAPart() throws {
    var r = PartRegistry()
    try r.register(FakePrompt.self, axis: .prompt)
    let p = try r.prompt(PartBox(kind: "fakePrompt", settings: .empty))
    XCTAssertEqual(p.box, PartBox(kind: "fakePrompt", settings: .empty))
    XCTAssertEqual(r.kinds(on: .prompt), ["fakePrompt"])
}
func testRegistryErrors() throws {
    var r = PartRegistry()
    try r.register(FakePrompt.self, axis: .prompt)
    XCTAssertThrowsError(try r.register(FakePrompt.self, axis: .response)) { XCTAssertEqual($0 as? RegistryError, .duplicateKind("fakePrompt")) }
    XCTAssertThrowsError(try r.prompt(PartBox(kind: "nope", settings: .empty))) { XCTAssertEqual($0 as? RegistryError, .unknownPart("nope")) }
    XCTAssertThrowsError(try r.evaluator(PartBox(kind: "fakePrompt", settings: .empty))) { XCTAssertEqual($0 as? RegistryError, .wrongAxis("fakePrompt")) }
}
func testBoxKeepsSettings() throws {
    var r = PartRegistry()
    try r.register(FakePrompt.self, axis: .prompt)
    let s = Settings(values: ["a": .number(1)])
    XCTAssertEqual(try r.prompt(PartBox(kind: "fakePrompt", settings: s)).settings, s)
}
```

---

### Task 7: TimeBase

**Files:**
- Create: `Packages/PracticeModel/Sources/PracticeModel/TimeBase.swift`, `Packages/PracticeModel/Tests/PracticeModelTests/TimeBaseTests.swift`

**Interfaces — Produces:**

```swift
public enum TimeBaseKind: String, Codable, Sendable { case metered, clip, free }
public enum TimeBase: Equatable, Hashable, Codable, Sendable {
    case metered(tempo: Double, beatsPerBar: Int, beatUnit: Int)
    case clip(speed: Double, bpm: Double?, beatOffsetSeconds: Double, countInSeconds: Double)
    case free(timeoutSeconds: Double, pauseSeconds: Double, strict: Bool)

    public var kind: TimeBaseKind
    public var baseValue: Double                       // tempo, speed, or timeoutSeconds
    public func withBaseValue(_ value: Double) -> TimeBase
    public static func descriptors(for kind: TimeBaseKind) -> [SettingDescriptor]
    public static func standard(_ kind: TimeBaseKind) -> TimeBase      // built from the defaults below
    public static let maximumRampTempo: Double         // 180
}
```

**Descriptors.** `B` is the basic constraint, `A` the advanced constraint.

| Kind | Key | Default | B | A |
|---|---|---|---|---|
| metered | `tempo` | 100 | 1...300 step 1 | 1...300 step 0.1 |
| metered | `beatsPerBar` | 4 | 1...16 step 1 | same |
| metered | `beatUnit` | 4 | choices 2, 4, 8, 16 | same |
| clip | `speed` | 1.0 | 0.5...1.0 step 0.05 | same |
| clip | `bpm` | 0 (0 = no click) | 0...300 step 1 | 0...300 step 0.1 |
| clip | `beatOffsetSeconds` | 0 | 0...60 step 0.01 | same |
| clip | `countInSeconds` | 2 | 0...10 step 1 | same |
| free | `timeoutSeconds` | 5 | 1...60 step 1 | same |
| free | `pauseSeconds` | 0.5 | none (hidden) | 0...10 step 0.1 |
| free | `strict` | false | none (hidden) | any bool |

**Tests (`TimeBaseTests`):**

```swift
func testStandardValues() {
    XCTAssertEqual(TimeBase.standard(.free), .free(timeoutSeconds: 5, pauseSeconds: 0.5, strict: false))
    XCTAssertEqual(TimeBase.standard(.clip), .clip(speed: 1.0, bpm: nil, beatOffsetSeconds: 0, countInSeconds: 2))
    XCTAssertEqual(TimeBase.standard(.metered), .metered(tempo: 100, beatsPerBar: 4, beatUnit: 4))
}
func testBaseValueRoundTrip() {
    XCTAssertEqual(TimeBase.standard(.metered).withBaseValue(90).baseValue, 90)
    XCTAssertEqual(TimeBase.standard(.clip).withBaseValue(0.75).baseValue, 0.75)
    XCTAssertEqual(TimeBase.standard(.free).withBaseValue(8).baseValue, 8)
    XCTAssertEqual(TimeBase.standard(.free).withBaseValue(8).kind, .free)
}
func testEveryDescriptorObeysTheRules() {
    for kind in [TimeBaseKind.metered, .clip, .free] {
        for d in TimeBase.descriptors(for: kind) { XCTAssertTrue(d.problems().isEmpty, d.key) }
    }
}
func testPauseAndStrictAreAdvancedOnly() {
    let d = TimeBase.descriptors(for: .free)
    XCTAssertNil(d.first { $0.key == "pauseSeconds" }?.basic)
    XCTAssertNil(d.first { $0.key == "strict" }?.basic)
    XCTAssertNotNil(d.first { $0.key == "timeoutSeconds" }?.basic)
}
```

---

### Task 8: Target and Pool

**Files:**
- Create: `Packages/PracticeModel/Sources/PracticeModel/Target.swift`, `Packages/PracticeModel/Sources/PracticeModel/Pool.swift`
- Create: `Packages/PracticeModel/Tests/PracticeModelTests/TargetTests.swift`, `Packages/PracticeModel/Tests/PracticeModelTests/PoolTests.swift`

**Interfaces — Consumes:** `Pitch`, `Instrument`, `Chord`, `BuiltInCatalogs` (Tasks 1 to 4).

**Interfaces — Produces:**

```swift
public struct PhraseNote: Hashable, Codable, Sendable {
    public let pitch: Pitch
    public let startBeat: Double
    public let lengthBeats: Double
    public let position: FretPosition?
    public let pinned: Bool
    public init(pitch: Pitch, startBeat: Double, lengthBeats: Double, position: FretPosition?, pinned: Bool)
}
public struct Phrase: Hashable, Codable, Sendable {
    public let notes: [PhraseNote]
    public init(notes: [PhraseNote])
    public static let maximumNotes: Int       // 64
    /// Shifts every pitch. Erases each position that is not pinned. Returns nil if a pitch leaves `range`.
    public func transposed(by semitones: Int, in range: PitchRange) -> Phrase?
}
public enum MediaSourceKind: String, Codable, Sendable { case localFile, recordedTake, youTube }
public struct MediaRef: Hashable, Codable, Sendable {
    public let id: UUID
    public let source: MediaSourceKind
    public let displayName: String
    public let durationSeconds: Double
    public let youTubeID: String?
    public init(id: UUID, source: MediaSourceKind, displayName: String, durationSeconds: Double, youTubeID: String?)
}
public struct ClipTarget: Hashable, Codable, Sendable {
    public let media: MediaRef
    public let start: Double
    public let end: Double
    public init(media: MediaRef, start: Double, end: Double)
}
public enum Target: Hashable, Codable, Sendable {
    case note(pitchClass: Int, octave: Int?)          // nil octave = any octave in the register range
    case interval(semitones: Int, ascending: Bool)
    case phrase(Phrase)
    case chord(Chord)
    case clip(ClipTarget)
    public var answerLabel: String
    public var isSingleNote: Bool                     // note, interval, phrase
    public var isClip: Bool
}

public struct PoolItem: Hashable, Sendable {
    public let id: String                 // "<source index>/<transposition index>/<inversion>"
    public let target: Target
    public let sourceIndex: Int
    public init(id: String, target: Target, sourceIndex: Int)
}
public struct SkippedKey: Equatable, Sendable {
    public let sourceIndex: Int
    public let semitones: Int
    public init(sourceIndex: Int, semitones: Int)
}
public struct PoolExpansion: Equatable, Sendable {
    public let items: [PoolItem]
    public let skipped: [SkippedKey]
    public var labels: [String]           // distinct answer labels, in order of first appearance
    public init(items: [PoolItem], skipped: [SkippedKey])
}
public struct Pool: Equatable, Hashable, Codable, Sendable {
    public let targets: [Target]
    public let transposition: [Int]       // semitone offsets in order. Empty = no transposition.
    public let inversions: Bool           // expand each chord into all its inversions
    public init(targets: [Target], transposition: [Int], inversions: Bool)
    public static let allTwelveKeys: [Int]        // 0...11
    public static let circleOfFourths: [Int]      // 0 5 10 3 8 1 6 11 4 9 2 7
    public func expanded(for instrument: Instrument) -> PoolExpansion
}
```

**Rules.**

- `answerLabel`: a note gives its pitch class name. An interval gives the name of the built-in row with that number of semitones, or the number as text if no row exists. A chord gives `quality.name`, and `"maj"` when the name is empty. A phrase gives `""`. A clip gives `media.displayName`.
- `expanded` goes target by target, then key by key, then inversion by inversion. This is the order "one lick in all keys before the next lick" of the main spec.
- An empty `transposition` behaves as `[0]`. The transposition index in the id is the index in the list.
- A note target shifts its pitch class, and its octave stays. An interval target and a clip target ignore the transposition and appear once, with the id `"<i>/0/0"`.
- A chord shifts its root. With `inversions` on, one item exists for each inversion from 0 to `inversionCount − 1`.
- A phrase uses `Phrase.transposed`. If the result is nil, the pool tries 12 semitones up, then 12 semitones down. If both are nil, the key goes to `skipped`.

**Tests:** `q` is the helper of Task 4.

```swift
// TargetTests
func testAnswerLabels() {
    XCTAssertEqual(Target.note(pitchClass: 6, octave: nil).answerLabel, "F#")
    XCTAssertEqual(Target.interval(semitones: 4, ascending: true).answerLabel, "M3")
    XCTAssertEqual(Target.interval(semitones: 15, ascending: true).answerLabel, "15")
    XCTAssertEqual(Target.chord(Chord(root: 0, quality: q("maj"), inversion: 0)).answerLabel, "maj")
    XCTAssertEqual(Target.chord(Chord(root: 0, quality: q("m7"), inversion: 0)).answerLabel, "m7")
}
func testPhraseTransposeErasesAutoPositionsAndKeepsPinned() {
    let n1 = PhraseNote(pitch: Pitch(midi: 40), startBeat: 0, lengthBeats: 1, position: FretPosition(string: 0, fret: 0), pinned: false)
    let n2 = PhraseNote(pitch: Pitch(midi: 43), startBeat: 1, lengthBeats: 1, position: FretPosition(string: 0, fret: 3), pinned: true)
    let moved = Phrase(notes: [n1, n2]).transposed(by: 2, in: Instrument.guitar6.range)
    XCTAssertEqual(moved?.notes.map { $0.pitch.midi }, [42, 45])
    XCTAssertNil(moved?.notes[0].position)
    XCTAssertEqual(moved?.notes[1].position, FretPosition(string: 0, fret: 3))
}

// PoolTests
func testChordPoolSize() {
    let pool = Pool(targets: [.chord(Chord(root: 0, quality: q("maj"), inversion: 0)),
                              .chord(Chord(root: 0, quality: q("min"), inversion: 0))],
                    transposition: Pool.allTwelveKeys, inversions: true)
    let e = pool.expanded(for: .guitar6)
    XCTAssertEqual(e.items.count, 72)                 // 2 qualities x 12 roots x 3 inversions
    XCTAssertEqual(e.labels, ["maj", "m"])
    XCTAssertEqual(e.items[0].id, "0/0/0")
    XCTAssertEqual(e.items[3].id, "0/1/0")
    XCTAssertEqual(e.items[36].sourceIndex, 1)
}
func testNoTranspositionMeansOneKey() {
    let pool = Pool(targets: [.note(pitchClass: 2, octave: nil)], transposition: [], inversions: false)
    XCTAssertEqual(pool.expanded(for: .guitar6).items.map { $0.id }, ["0/0/0"])
}
func testPhraseMovesByAnOctaveToStayInRange() {
    let low = Phrase(notes: [PhraseNote(pitch: Pitch(midi: 40), startBeat: 0, lengthBeats: 1, position: nil, pinned: false)])
    let e = Pool(targets: [.phrase(low)], transposition: [-2], inversions: false).expanded(for: .guitar6)
    XCTAssertTrue(e.skipped.isEmpty)
    guard case .phrase(let p)? = e.items.first?.target else { return XCTFail() }
    XCTAssertEqual(p.notes[0].pitch.midi, 50)         // 38 is too low, so 38 + 12
}
func testPhraseThatFitsNowhereIsSkipped() {
    let wide = Phrase(notes: [40, 88].map { PhraseNote(pitch: Pitch(midi: $0), startBeat: 0, lengthBeats: 1, position: nil, pinned: false) })
    let e = Pool(targets: [.phrase(wide)], transposition: [1], inversions: false).expanded(for: .guitar6)
    XCTAssertTrue(e.items.isEmpty)
    XCTAssertEqual(e.skipped, [SkippedKey(sourceIndex: 0, semitones: 1)])
}
```

---

### Task 9: Selectors

**Files:**
- Create: `Packages/PracticeModel/Sources/PracticeModel/Selectors.swift`, `Packages/PracticeModel/Tests/PracticeModelTests/SelectorsTests.swift`

**Interfaces — Consumes:** `Selector`, `MotifPart`, `Capability` (Task 6), `PoolItem` (Task 8), `Verdict` (Task 6), `Settings` (Task 5), `SequenceRandom`, `TableStats` (Task 6 test support).

**Interfaces — Produces:**

```swift
public protocol RandomSource { mutating func nextUnit() -> Double }      // 0 ..< 1
public struct SystemRandom: RandomSource { public init() }
public protocol ItemStats { func recentVerdicts(itemID: String) -> [Verdict] }   // oldest first
public struct SelectorState: Equatable, Codable, Sendable {
    public var previous: Int?
    public var cursor: Int
    public init(previous: Int?, cursor: Int)
    public static let start: SelectorState        // nil, 0
}
public struct RandomSelector: Selector            // kind "random"
public struct OrderedSelector: Selector           // kind "ordered"
public struct WeightedSelector: Selector {        // kind "weighted"
    public static func weight(for verdicts: [Verdict], window: Int) -> Double
}
```

**Descriptors.**

| Kind | Key | Default | B | A |
|---|---|---|---|---|
| random, weighted | `excludePrevious` | true | none (hidden) | any bool |
| weighted | `window` | 20 | none (hidden) | 5...100 step 1 |

**Rules.**

- `pick` returns nil only for an empty list. It sets `state.previous` to the result.
- `OrderedSelector` returns `state.cursor` modulo the count, then adds 1 to the cursor. It does not restart between laps, because the caller keeps the state.
- The candidates of `RandomSelector` and `WeightedSelector` are all indexes, minus `state.previous` when `excludePrevious` is on and the list has more than one item.
- `RandomSelector` returns the candidate at `Int(random.nextUnit() × candidates.count)`, limited to the last candidate.
- `weight`: take the last `window` verdicts. With none, return 3. Otherwise return `1 + 2 × failures ÷ count`.
- `WeightedSelector` computes `r = random.nextUnit() × sum of candidate weights`. It walks the candidates in index order, subtracts each weight from `r`, and returns the first candidate at which `r` is less than 0. If rounding leaves no candidate, it returns the last one. With `stats == nil`, every weight is 3.

**Tests (`SelectorsTests`):** `items(n)` is a helper that returns `n` note items with the ids `"0/0/0"`, `"1/0/0"`, and so on.

```swift
func testOrderedContinuesAndWraps() {
    let s = OrderedSelector(settings: .empty); var st = SelectorState.start; var r: any RandomSource = SequenceRandom([0])
    let picks = (0..<5).map { _ in s.pick(from: items(3), state: &st, stats: nil, random: &r)! }
    XCTAssertEqual(picks, [0, 1, 2, 0, 1])
}
func testRandomExcludesPrevious() {
    let s = RandomSelector(settings: .empty); var st = SelectorState(previous: 0, cursor: 0); var r: any RandomSource = SequenceRandom([0.0])
    XCTAssertEqual(s.pick(from: items(3), state: &st, stats: nil, random: &r), 1)   // candidates are 1 and 2
    XCTAssertEqual(st.previous, 1)
}
func testOneItemPoolStillPicks() {                                                   // Review Focus 2
    let s = RandomSelector(settings: .empty); var st = SelectorState(previous: 0, cursor: 0); var r: any RandomSource = SequenceRandom([0.99])
    XCTAssertEqual(s.pick(from: items(1), state: &st, stats: nil, random: &r), 0)
    let w = WeightedSelector(settings: .empty)
    XCTAssertEqual(w.pick(from: items(1), state: &st, stats: nil, random: &r), 0)
}
func testEmptyPoolReturnsNil() {
    let s = RandomSelector(settings: .empty); var st = SelectorState.start; var r: any RandomSource = SequenceRandom([0])
    XCTAssertNil(s.pick(from: [], state: &st, stats: nil, random: &r))
}
func testWeightFormula() {
    XCTAssertEqual(WeightedSelector.weight(for: [], window: 20), 3)
    XCTAssertEqual(WeightedSelector.weight(for: [.pass, .pass], window: 20), 1)
    XCTAssertEqual(WeightedSelector.weight(for: [.fail, .fail], window: 20), 3)
    XCTAssertEqual(WeightedSelector.weight(for: [.fail, .pass, .pass, .pass], window: 20), 1.5)
    XCTAssertEqual(WeightedSelector.weight(for: [.fail, .fail, .pass, .pass], window: 2), 1)   // only the last 2 count
}
func testWeightedWalk() {
    // weights: item 0 = 1 (all pass), item 1 = 3 (all fail), item 2 = 3 (no history). Sum 7.
    let stats = TableStats(["0/0/0": [.pass, .pass], "1/0/0": [.fail, .fail]])
    let s = WeightedSelector(settings: Settings(values: ["excludePrevious": .bool(false)]))
    func pick(_ u: Double) -> Int? {
        var st = SelectorState.start; var r: any RandomSource = SequenceRandom([u])
        return s.pick(from: items(3), state: &st, stats: stats, random: &r)
    }
    XCTAssertEqual(pick(0.0), 0)      // r = 0
    XCTAssertEqual(pick(0.2), 1)      // r = 1.4
    XCTAssertEqual(pick(0.9), 2)      // r = 6.3
}
```

---

### Task 10: Progressions

**Files:**
- Create: `Packages/PracticeModel/Sources/PracticeModel/Progressions.swift`, `Packages/PracticeModel/Tests/PracticeModelTests/ProgressionsTests.swift`

**Interfaces — Consumes:** `Progression`, `Capability` (Task 6), `AttemptResult`, `Verdict` (Task 6), `Settings` (Task 5).

**Interfaces — Produces:**

```swift
public enum Step: Equatable, Sendable { case attempt(value: Double), lapComplete }
public struct ProgressionState: Equatable, Codable, Sendable {
    public var base: Double
    public var holdAtEnd: Bool
    public var index: Int                 // position in the list of ramp values
    public var passesAtValue: Int
    public var triesAtValue: Int
    public var attemptsInLap: Int
    public var highestClean: Double?
    public var lapEnded: Bool
    public var succeeded: Bool
    public init(base: Double, holdAtEnd: Bool, index: Int, passesAtValue: Int, triesAtValue: Int,
                attemptsInLap: Int, highestClean: Double?, lapEnded: Bool, succeeded: Bool)
}
public enum Ramp {
    /// base, base + step, ... and the end value last. [base] if step <= 0 or end <= base.
    public static func values(base: Double, end: Double, step: Double) -> [Double]
}
public struct FixedTempo: Progression        // kind "fixed"
public struct ScheduledRamp: Progression     // kind "scheduledRamp", requires [.rampableTimeBase]
public struct CheckedRamp: Progression {     // kind "checkedRamp", requires [.verdict, .rampableTimeBase]
    public func attemptLimit(base: Double) -> Int
}
```

`ScheduledRamp` and `CheckedRamp` read `end` and `step` through one shared internal helper. A shared base class is not possible for structs.

**Descriptors.**

| Kind | Key | Default | B | A |
|---|---|---|---|---|
| both ramps | `span` (end = base + span) | 40 | 1...200 step 1 | 0.05...200 step 0.05 |
| both ramps | `step` | 4 | none (hidden) | 0.05...50 step 0.05 |
| scheduledRamp | `attemptsPerStep` | 1 | 1...20 step 1 | same |
| checkedRamp | `passesToAdvance` | 3 | none (hidden) | 1...10 step 1 |
| checkedRamp | `inARow` | true | none (hidden) | any bool |
| checkedRamp | `triesPerValue` | 10 | none (hidden) | 1...50 step 1 |
| checkedRamp | `onFail` | `stepDown` | none (hidden) | choices `stepDown`, `stop` |
| checkedRamp | `attemptLimit` (0 = calculated) | 0 | none (hidden) | 0...999 step 1 |

For a `Clip` motif the builder writes `span` and `step` as speed fractions, for example 0.25 and 0.05. The ramp logic does not know the unit.

**Rules.**

- `begin` returns a state with the base, the hold flag, index 0, zero counters, `highestClean` nil, and both flags false.
- `FixedTempo.next`: `.attempt(base)` while `attemptsInLap == 0`, then `.lapComplete`. `record` adds 1 to `attemptsInLap`.
- `ScheduledRamp.next`: the value index is `attemptsInLap ÷ attemptsPerStep`. Past the last value, it returns `.lapComplete`, or with `holdAtEnd` it returns the last value. `record` adds 1 to `attemptsInLap`.
- `CheckedRamp.attemptLimit`: the `attemptLimit` setting if it is more than 0. Otherwise the number of ramp values times `triesPerValue`.
- `CheckedRamp.next`: `.lapComplete` if `lapEnded`. With `holdAtEnd` off, also `.lapComplete` if `attemptsInLap` has reached the limit. Otherwise `.attempt` with the value at `index`.
- `CheckedRamp.record`, in this order:
  1. Add 1 to `attemptsInLap`.
  2. If the verdict is nil, stop. The attempt is not a try.
  3. If `succeeded` is true, stop. This is the hold at the end value.
  4. Add 1 to `triesAtValue`. A pass adds 1 to `passesAtValue`. A fail sets `passesAtValue` to 0 when `inARow` is on.
  5. If `passesAtValue` has reached `passesToAdvance`: set `highestClean` to the larger of itself and the current value. At the last value, set `succeeded`, and set `lapEnded` unless `holdAtEnd` is on. Otherwise add 1 to `index`. Reset both counters.
  6. Else if `triesAtValue` has reached `triesPerValue`: with `stop`, set `lapEnded`. With `stepDown`, subtract 1 from `index` if it is more than 0. Reset both counters.

**Tests (`ProgressionsTests`):** `pass`, `fail`, and `none` are helpers that return an `AttemptResult` with that verdict. `ramp(...)` builds a `CheckedRamp` with `span` 8 and `step` 4 plus the given settings.

```swift
func testRampValues() {
    XCTAssertEqual(Ramp.values(base: 100, end: 140, step: 4).count, 11)
    XCTAssertEqual(Ramp.values(base: 100, end: 110, step: 4), [100, 104, 108, 110])
    XCTAssertEqual(Ramp.values(base: 100, end: 140, step: 0), [100])      // Review Focus 3
    XCTAssertEqual(Ramp.values(base: 100, end: 90, step: 4), [100])
}
func testFixedTempoLapIsOneAttempt() {
    let p = FixedTempo(settings: .empty); var s = p.begin(base: 90, holdAtEnd: false)
    XCTAssertEqual(p.next(&s), .attempt(value: 90))
    p.record(pass, state: &s)
    XCTAssertEqual(p.next(&s), .lapComplete)
}
func testScheduledRampStepsByAttemptCount() {
    let p = ScheduledRamp(settings: Settings(values: ["span": .number(8), "step": .number(4), "attemptsPerStep": .number(2)]))
    var s = p.begin(base: 100, holdAtEnd: false); var seen: [Double] = []
    while case .attempt(let v) = p.next(&s) { seen.append(v); p.record(fail, state: &s) }
    XCTAssertEqual(seen, [100, 100, 104, 104, 108, 108])
}
func testCheckedRampDesignExample() {
    // 100 to 108, step 4. Three passes, three passes, ten fails, three passes, three passes.
    let p = ramp(); var s = p.begin(base: 100, holdAtEnd: false); var seen: [Double] = []
    let script = [pass, pass, pass, pass, pass, pass] + Array(repeating: fail, count: 10) + [pass, pass, pass, pass, pass, pass]
    for r in script { guard case .attempt(let v) = p.next(&s) else { break }; seen.append(v); p.record(r, state: &s) }
    XCTAssertEqual(Array(seen[0..<7]), [100, 100, 100, 104, 104, 104, 108])
    XCTAssertEqual(seen[16], 104)                 // after the step down
    XCTAssertEqual(seen[19], 108)
    XCTAssertEqual(seen.count, 22)
    XCTAssertEqual(p.next(&s), .lapComplete)
    XCTAssertEqual(s.highestClean, 108)
    XCTAssertTrue(s.succeeded)
}
func testLimitEndsALapThatNeverSucceeds() {
    let p = ramp(); var s = p.begin(base: 100, holdAtEnd: false); var count = 0
    XCTAssertEqual(p.attemptLimit(base: 100), 30)                 // 3 values x 10 tries
    while case .attempt(let v) = p.next(&s) { XCTAssertEqual(v, 100); p.record(fail, state: &s); count += 1 }
    XCTAssertEqual(count, 30)
    XCTAssertNil(s.highestClean)
    XCTAssertFalse(s.succeeded)
}
func testNoVerdictIsNotATryButCountsForTheLimit() {
    let p = ramp(); var s = p.begin(base: 100, holdAtEnd: false)
    for _ in 0..<5 { p.record(none, state: &s) }
    XCTAssertEqual(s.triesAtValue, 0)
    XCTAssertEqual(s.attemptsInLap, 5)
    var count = 5
    while case .attempt = p.next(&s) { p.record(none, state: &s); count += 1 }
    XCTAssertEqual(count, 30)
}
func testStopPolicyEndsTheLap() {
    let p = ramp(["onFail": .text("stop")]); var s = p.begin(base: 100, holdAtEnd: false)
    for _ in 0..<10 { p.record(fail, state: &s) }
    XCTAssertEqual(p.next(&s), .lapComplete)
}
func testHoldAtEndKeepsTheEndValue() {
    let p = ramp(); var s = p.begin(base: 100, holdAtEnd: true)
    for _ in 0..<9 { p.record(pass, state: &s) }
    XCTAssertTrue(s.succeeded)
    for _ in 0..<50 { XCTAssertEqual(p.next(&s), .attempt(value: 108)); p.record(fail, state: &s) }
    XCTAssertEqual(s.highestClean, 108)           // a later failure does not reduce it
}
func testPassesNeedNotBeInARowWhenTheSettingIsOff() {
    let p = ramp(["inARow": .bool(false)]); var s = p.begin(base: 100, holdAtEnd: false)
    for r in [pass, fail, pass, fail, pass] { p.record(r, state: &s) }
    XCTAssertEqual(p.next(&s), .attempt(value: 104))
}
```

---

### Task 11: End conditions and the standard parts

**Files:**
- Create: `Packages/PracticeModel/Sources/PracticeModel/EndConditions.swift`, `Packages/PracticeModel/Sources/PracticeModel/StandardParts.swift`
- Create: `Packages/PracticeModel/Tests/PracticeModelTests/EndConditionsTests.swift`, `Packages/PracticeModel/Tests/PracticeModelTests/StandardPartsTests.swift`

**Interfaces — Consumes:** the part protocols, `PartRegistry` (Task 6), `Settings` (Task 5). `PartRegistry.standard` also registers the parts of Tasks 9 and 10.

**Interfaces — Produces:**

```swift
public struct MotifProgress: Equatable, Sendable {
    public var lapsCompleted: Int
    public var elapsedSeconds: Double
    public var extraLaps: Int             // from the "more" button
    public var extraSeconds: Double
    public init(lapsCompleted: Int, elapsedSeconds: Double, extraLaps: Int, extraSeconds: Double)
    public static let start: MotifProgress
}
public struct LapCount: EndCondition          // kind "lapCount", isTimeBased false
public struct Duration: EndCondition          // kind "duration", isTimeBased true

public struct NoteNamePrompt: Prompt          // kind "noteName",  provides [.promptEndsBeforeAnswer]
public struct IntervalPrompt: Prompt          // kind "interval",  provides [.promptEndsBeforeAnswer]
public struct NotationPrompt: Prompt          // kind "notation"
public struct ChordPrompt: Prompt             // kind "chord"
public struct ClipPrompt: Prompt              // kind "clip"
public struct MicResponse: Response           // kind "mic",  provides [.notesPerformance]
public struct TapResponse: Response           // kind "tap",  provides [.choicePerformance], requires [.twoOrMoreLabels]
public struct NoResponse: Response            // kind "noResponse"
public struct NoEvaluator: Evaluator          // kind "noEvaluator", earnsPoints false, grade returns .ungraded
public struct SelfEvaluator: Evaluator        // kind "self", provides [.verdict], earnsPoints false,
                                              // grade returns AttemptResult(verdict: context.selfGrade, score: nil, measurements: [])
public extension PartRegistry { static var standard: PartRegistry { get } }
public enum TapQuiz { public static let maximumButtons: Int }     // 8
```

`ChordPrompt` and `ClipPrompt` add `.audibleDuringAnswer` to `provides` when their audio plays during the answer: `ChordPrompt` when `audible` is true, `ClipPrompt` when `audiblePasses` is more than 0. `NotationPrompt` adds `.promptEndsBeforeAnswer` when `disclosure` is `heard`.

**Descriptors.**

| Kind | Key | Default | B | A |
|---|---|---|---|---|
| lapCount | `laps` | 1 | 1...99 step 1 | same |
| duration | `seconds` | 300 | 60...3600 step 60 | 10...3600 step 10 |
| noteName | `showRegister` | true | any bool | same |
| interval | `referenceTone` | true | any bool | same |
| interval | `disclosure` | `named` | choices `named`, `blind` | same |
| notation | `display` | `tab` | choices `tab`, `notation` | same |
| notation | `disclosure` | `shown` | choices `shown`, `heard`, `both` | same |
| notation | `previewBeats` | 0 | 0...16 step 1 | same |
| notation | `maxPlays` | 2 | 1...10 step 1 | same |
| chord | `barsPerChord` | 2 | 1...16 step 1 | same |
| chord | `playback` | `block` | choices `block`, `arpeggio` | same |
| chord | `audible` | false | any bool | same |
| clip | `audiblePasses` | 1 | 0...20 step 1 | same |
| clip | `silentPasses` | 0 | 0...20 step 1 | same |
| mic | `autoReview` | false | any bool | same |

`isComplete`: `LapCount` returns `lapsCompleted >= laps + extraLaps`. `Duration` returns `elapsedSeconds >= seconds + extraSeconds`.

`PartRegistry.standard` registers, in this order: the five prompts, the three responses, `NoEvaluator`, `SelfEvaluator`, `FixedTempo`, `ScheduledRamp`, `CheckedRamp`, `LapCount`, `Duration`, `RandomSelector`, `OrderedSelector`, `WeightedSelector`.

**Tests:**

```swift
// EndConditionsTests
func testLapCountWithExtension() {
    let e = LapCount(settings: Settings(values: ["laps": .number(3)]))
    XCTAssertFalse(e.isComplete(MotifProgress(lapsCompleted: 2, elapsedSeconds: 0, extraLaps: 0, extraSeconds: 0)))
    XCTAssertTrue(e.isComplete(MotifProgress(lapsCompleted: 3, elapsedSeconds: 0, extraLaps: 0, extraSeconds: 0)))
    XCTAssertFalse(e.isComplete(MotifProgress(lapsCompleted: 3, elapsedSeconds: 0, extraLaps: 2, extraSeconds: 0)))
    XCTAssertFalse(e.isTimeBased)
}
func testDurationWithExtension() {
    let e = Duration(settings: .empty)                    // 300 seconds
    XCTAssertFalse(e.isComplete(MotifProgress(lapsCompleted: 50, elapsedSeconds: 299, extraLaps: 0, extraSeconds: 0)))
    XCTAssertTrue(e.isComplete(MotifProgress(lapsCompleted: 0, elapsedSeconds: 300, extraLaps: 0, extraSeconds: 0)))
    XCTAssertFalse(e.isComplete(MotifProgress(lapsCompleted: 0, elapsedSeconds: 300, extraLaps: 0, extraSeconds: 60)))
    XCTAssertTrue(e.isTimeBased)
}

// StandardPartsTests
func testStandardRegistryContents() {
    let r = PartRegistry.standard
    XCTAssertEqual(r.kinds(on: .prompt), ["noteName", "interval", "notation", "chord", "clip"])
    XCTAssertEqual(r.kinds(on: .response), ["mic", "tap", "noResponse"])
    XCTAssertEqual(r.kinds(on: .evaluator), ["noEvaluator", "self"])
    XCTAssertEqual(r.kinds(on: .progression), ["fixed", "scheduledRamp", "checkedRamp"])
    XCTAssertEqual(r.kinds(on: .endCondition), ["lapCount", "duration"])
    XCTAssertEqual(r.kinds(on: .selector), ["random", "ordered", "weighted"])
}
func testEveryStandardDescriptorObeysTheRules() {
    let r = PartRegistry.standard
    for axis in PartAxis.allCases { for kind in r.kinds(on: axis) {
        for d in r.descriptors(kind: kind)! { XCTAssertTrue(d.problems().isEmpty, "\(kind).\(d.key)") }
    } }
}
func testSelfEvaluatorPassesTheTapThrough() {
    let e = SelfEvaluator(settings: .empty)
    let t = Target.note(pitchClass: 0, octave: nil)
    func ctx(_ v: Verdict?) -> GradeContext { GradeContext(timeBase: .standard(.metered), instrument: .guitar6, selfGrade: v) }
    XCTAssertEqual(e.grade(.none, target: t, context: ctx(.pass)).verdict, .pass)
    XCTAssertNil(e.grade(.none, target: t, context: ctx(nil)).verdict)
    XCTAssertNil(e.grade(.none, target: t, context: ctx(.pass)).score)
    XCTAssertNil(NoEvaluator(settings: .empty).grade(.none, target: t, context: ctx(.pass)).verdict)
}
func testConditionalCapabilities() {
    XCTAssertTrue(ClipPrompt(settings: .empty).provides.contains(.audibleDuringAnswer))
    XCTAssertFalse(ClipPrompt(settings: Settings(values: ["audiblePasses": .number(0), "silentPasses": .number(1)])).provides.contains(.audibleDuringAnswer))
    XCTAssertTrue(NotationPrompt(settings: Settings(values: ["disclosure": .text("heard")])).provides.contains(.promptEndsBeforeAnswer))
    XCTAssertFalse(NotationPrompt(settings: .empty).provides.contains(.promptEndsBeforeAnswer))
}
```

---

### Task 12: Motif, library, slot, and routine

**Files:**
- Create: `Packages/PracticeModel/Sources/PracticeModel/Motif.swift`, `Packages/PracticeModel/Sources/PracticeModel/Routine.swift`
- Create: `Packages/PracticeModel/Tests/PracticeModelTests/MotifTests.swift`, `Packages/PracticeModel/Tests/PracticeModelTests/RoutineTests.swift`
- Modify: `Packages/PracticeModel/Tests/PracticeModelTests/TestSupport.swift` (add `Fixtures`)

**Interfaces — Consumes:** everything from Tasks 5 to 11.

**Interfaces — Produces:**

```swift
public struct Motif: Identifiable, Sendable {
    public let id: UUID
    public var name: String
    public var contentVersion: Int
    public var timeBase: TimeBase
    public var prompt: any Prompt
    public var response: any Response
    public var evaluator: any Evaluator
    public var progression: any Progression
    public var endCondition: any EndCondition
    public var selector: any Selector
    public var pool: Pool
    public init(id: UUID, name: String, contentVersion: Int, timeBase: TimeBase, prompt: any Prompt,
                response: any Response, evaluator: any Evaluator, progression: any Progression,
                endCondition: any EndCondition, selector: any Selector, pool: Pool)
    /// True when the edit changes what the user plays or who judges it: the pool differs, or the evaluator kind differs.
    public static func contentChanged(from old: Motif, to new: Motif) -> Bool
}
extension Motif: Equatable {
    // Write == by hand. The compiler cannot synthesize it for `any` parts.
    // It compares id, name, contentVersion, timeBase, pool, and the box of each of the six parts.
    public static func == (lhs: Motif, rhs: Motif) -> Bool
}

public struct MotifLibrary: Sendable {
    public private(set) var motifs: [UUID: Motif]
    public init(motifs: [UUID: Motif])
    public mutating func add(_ motif: Motif)
    /// Replaces the motif with the same id. Sets contentVersion to old + 1 if the content changed, else keeps the old version.
    public mutating func update(_ motif: Motif) throws           // LibraryError.missingMotif
    public mutating func remove(id: UUID)
    public mutating func duplicate(id: UUID, newID: UUID) throws -> Motif   // name + " copy", contentVersion 1
}
public enum LibraryError: Error, Equatable { case missingMotif(UUID) }

public struct Slot: Identifiable, Equatable, Codable, Sendable {
    public let id: UUID
    public var motifID: UUID
    public var baseValue: Double?         // overrides tempo, speed, or timeout
    public var progression: PartBox?
    public var endCondition: PartBox?
    public init(id: UUID, motifID: UUID, baseValue: Double?, progression: PartBox?, endCondition: PartBox?)
}
public struct Routine: Identifiable, Equatable, Codable, Sendable {
    public let id: UUID
    public var name: String
    public var instrument: Instrument
    public var laps: Int                  // 1...99
    public var slots: [Slot]
    public init(id: UUID, name: String, instrument: Instrument, laps: Int, slots: [Slot])
    public static let maximumLaps: Int    // 99
    /// The motif of the slot with the overrides applied. The id and the content version do not change.
    public func effectiveMotif(for slot: Slot, library: MotifLibrary, registry: PartRegistry) throws -> Motif
    /// The ids of the routines, among `routines`, that have a slot for this motif.
    public static func routines(using motifID: UUID, in routines: [Routine]) -> [UUID]
}
```

`effectiveMotif` throws `LibraryError.missingMotif` when the library has no motif with that id. It throws a `RegistryError` when an override box has an unknown kind.

`Fixtures` in `TestSupport.swift`:

```swift
enum Fixtures {
    static func noteQuiz(id: UUID = UUID()) -> Motif     // free time base, NoteNamePrompt, MicResponse, FakeDetectorEvaluator,
                                                         // FixedTempo, LapCount, RandomSelector, pool of the notes D, E, F#
    static func registry() -> PartRegistry               // .standard plus FakeDetectorEvaluator
}
```

**Tests:**

```swift
// MotifTests
func testVersionRule() throws {
    var lib = MotifLibrary(motifs: [:]); let m = Fixtures.noteQuiz(); lib.add(m)
    var renamed = m; renamed.name = "New name"; renamed.timeBase = m.timeBase.withBaseValue(9)
    try lib.update(renamed)
    XCTAssertEqual(lib.motifs[m.id]?.contentVersion, 1)          // name and default: no new version

    var repooled = renamed
    repooled.pool = Pool(targets: [.note(pitchClass: 0, octave: nil)], transposition: [], inversions: false)
    try lib.update(repooled)
    XCTAssertEqual(lib.motifs[m.id]?.contentVersion, 2)          // pool: new version

    var regraded = lib.motifs[m.id]!; regraded.evaluator = SelfEvaluator(settings: .empty)
    try lib.update(regraded)
    XCTAssertEqual(lib.motifs[m.id]?.contentVersion, 3)          // evaluator kind: new version

    var tuned = lib.motifs[m.id]!; tuned.evaluator = SelfEvaluator(settings: Settings(values: ["x": .number(1)]))
    try lib.update(tuned)
    XCTAssertEqual(lib.motifs[m.id]?.contentVersion, 3)          // a parameter: no new version
}
func testLibraryCanChangeTheTimeBaseKind() throws {
    // The kind can change in the library. Only a slot cannot change it, and a slot has no field for it.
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

// RoutineTests
func testEffectiveMotifAppliesOverrides() throws {
    var lib = MotifLibrary(motifs: [:]); let m = Fixtures.noteQuiz(); lib.add(m)
    let slot = Slot(id: UUID(), motifID: m.id, baseValue: 8,
                    progression: nil,
                    endCondition: PartBox(kind: "duration", settings: Settings(values: ["seconds": .number(600)])))
    let routine = Routine(id: UUID(), name: "Thu", instrument: .guitar6, laps: 1, slots: [slot])
    let e = try routine.effectiveMotif(for: slot, library: lib, registry: Fixtures.registry())
    XCTAssertEqual(e.timeBase.baseValue, 8)
    XCTAssertEqual(e.timeBase.kind, m.timeBase.kind)
    XCTAssertEqual(e.endCondition.box.kind, "duration")
    XCTAssertEqual(e.progression.box, m.progression.box)          // no override: the default
    XCTAssertEqual(e.id, m.id)
    XCTAssertEqual(lib.motifs[m.id]?.endCondition.box.kind, "lapCount")   // the library motif did not change
}
func testSlotWithNoOverrideUsesTheDefaults() throws {
    var lib = MotifLibrary(motifs: [:]); let m = Fixtures.noteQuiz(); lib.add(m)
    let slot = Slot(id: UUID(), motifID: m.id, baseValue: nil, progression: nil, endCondition: nil)
    let routine = Routine(id: UUID(), name: "Mon", instrument: .guitar6, laps: 1, slots: [slot])
    XCTAssertEqual(try routine.effectiveMotif(for: slot, library: lib, registry: Fixtures.registry()), m)
}
func testErasedMotifThrows() {                                    // Review Focus 1
    let slot = Slot(id: UUID(), motifID: UUID(), baseValue: nil, progression: nil, endCondition: nil)
    let routine = Routine(id: UUID(), name: "x", instrument: .guitar6, laps: 1, slots: [slot])
    XCTAssertThrowsError(try routine.effectiveMotif(for: slot, library: MotifLibrary(motifs: [:]), registry: Fixtures.registry())) {
        XCTAssertEqual($0 as? LibraryError, .missingMotif(slot.motifID))
    }
}
func testRoutinesUsingAMotif() {
    let id = UUID()
    let a = Routine(id: UUID(), name: "a", instrument: .guitar6, laps: 1, slots: [Slot(id: UUID(), motifID: id, baseValue: nil, progression: nil, endCondition: nil)])
    let b = Routine(id: UUID(), name: "b", instrument: .guitar6, laps: 1, slots: [])
    XCTAssertEqual(Routine.routines(using: id, in: [a, b]), [a.id])
}
```

---

### Task 13: MotifValidator

**Files:**
- Create: `Packages/PracticeModel/Sources/PracticeModel/MotifValidator.swift`, `Packages/PracticeModel/Tests/PracticeModelTests/MotifValidatorTests.swift`

**Interfaces — Consumes:** `Motif`, `Fixtures` (Task 12), `Capability`, `MediaCapability`, `PartRegistry` (Task 6), `Ramp`, `TimeBase.maximumRampTempo`, `Phrase.maximumNotes`.

**Interfaces — Produces:**

```swift
public enum ValidationIssue: Equatable, Sendable {
    case missing(Capability, neededBy: String)        // neededBy = the kind of the part
    case emptyPool
    case timeBaseMismatch                             // clip time base without clip targets, or the reverse
    case rampAboveLimit(Double)
    case phraseTooLong(Int)
    case settingOutOfRange(kind: String, key: String)
}
public enum MotifValidator {
    /// `media` holds the capabilities of the media source of the motif. Pass [] for a motif with no clip.
    public static func validate(_ motif: Motif, instrument: Instrument, media: Set<MediaCapability>) -> [ValidationIssue]
    public static func provided(by motif: Motif, instrument: Instrument, media: Set<MediaCapability>) -> Set<Capability>
}
```

**Rules.** The caller passes the effective motif of a slot, so that an override is checked.

- `provided` is the union of `provides` of the six parts, plus these derived capabilities. `e` is `motif.pool.expanded(for: instrument)`.
  - `.singleNoteTargets` if `e.items` is not empty and every item target has `isSingleNote`.
  - `.twoOrMoreLabels` if `e.labels` has 2 or more entries.
  - `.rampableTimeBase` if the kind of the time base is not `free`.
  - `.beatSync` if the time base is `metered`, or it is `clip` and `media` contains `.beatSync`.
- Issues, in this order:
  1. `.emptyPool` if `e.items` is empty. No other check runs after it.
  2. `.timeBaseMismatch` if "the time base is clip" differs from "every item is a clip".
  3. One `.missing` for each capability that a part requires and `provided` does not contain. The order follows the parts: prompt, response, evaluator, progression, end condition, selector. Inside one part the order follows `Capability.allCases`.
  4. `.missing(.beatSync, neededBy: "clip")` if the time base is `clip` with a bpm that is not nil and `provided` has no `.beatSync`.
  5. `.rampAboveLimit(end)` if the time base is `metered`, the progression kind is a ramp, and `base + span` is more than 180.
  6. `.phraseTooLong(count)` for the first phrase with more than 64 notes.
  7. `.settingOutOfRange` for each stored setting of each part that the advanced constraint of its descriptor does not allow. A stored key with no descriptor is not an issue.

**Tests (`MotifValidatorTests`):** `v(_ m:)` calls `validate` with `.guitar6` and `[]`.

```swift
func testValidNoteQuiz() { XCTAssertEqual(v(Fixtures.noteQuiz()), []) }
func testCheckedRampNeedsAVerdict() {
    var m = Fixtures.noteQuiz(); m.timeBase = .standard(.metered)
    m.evaluator = NoEvaluator(settings: .empty); m.progression = CheckedRamp(settings: .empty)
    XCTAssertEqual(v(m), [.missing(.verdict, neededBy: "checkedRamp")])
    m.evaluator = SelfEvaluator(settings: .empty)
    XCTAssertEqual(v(m), [])
}
func testRampOnAFreeTimeBase() {
    var m = Fixtures.noteQuiz(); m.progression = ScheduledRamp(settings: .empty)      // the fixture is free
    XCTAssertEqual(v(m), [.missing(.rampableTimeBase, neededBy: "scheduledRamp")])
}
func testDetectorRefusesChordsAndTaps() {
    var m = Fixtures.noteQuiz()
    m.pool = Pool(targets: [.chord(Chord(root: 0, quality: BuiltInCatalogs.chordQualities.row(id: "maj")!, inversion: 0)),
                            .chord(Chord(root: 0, quality: BuiltInCatalogs.chordQualities.row(id: "min")!, inversion: 0))],
                  transposition: [], inversions: false)
    XCTAssertEqual(v(m), [.missing(.singleNoteTargets, neededBy: "fakeDetector")])
    m = Fixtures.noteQuiz(); m.response = TapResponse(settings: .empty)
    XCTAssertEqual(v(m), [.missing(.notesPerformance, neededBy: "fakeDetector")])
}
func testTapQuizNeedsTwoLabels() {
    var m = Fixtures.noteQuiz(); m.response = TapResponse(settings: .empty); m.evaluator = NoEvaluator(settings: .empty)
    m.pool = Pool(targets: [.note(pitchClass: 0, octave: nil)], transposition: Pool.allTwelveKeys, inversions: false)
    XCTAssertEqual(v(m), [])                                   // 12 roots give 12 labels
    m.pool = Pool(targets: [.interval(semitones: 4, ascending: true)], transposition: [], inversions: false)
    XCTAssertEqual(v(m), [.missing(.twoOrMoreLabels, neededBy: "tap")])
}
func testEmptyPoolAfterSkips() {                               // Review Focus 5
    var m = Fixtures.noteQuiz()
    let wide = Phrase(notes: [40, 88].map { PhraseNote(pitch: Pitch(midi: $0), startBeat: 0, lengthBeats: 1, position: nil, pinned: false) })
    m.pool = Pool(targets: [.phrase(wide)], transposition: [1], inversions: false)
    XCTAssertEqual(v(m), [.emptyPool])
}
func testClipRules() {
    let clip = ClipTarget(media: MediaRef(id: UUID(), source: .localFile, displayName: "Solo", durationSeconds: 30, youTubeID: nil), start: 2, end: 8)
    var m = Fixtures.noteQuiz(); m.pool = Pool(targets: [.clip(clip)], transposition: [], inversions: false)
    m.prompt = ClipPrompt(settings: .empty); m.response = NoResponse(settings: .empty); m.evaluator = NoEvaluator(settings: .empty)
    XCTAssertEqual(v(m), [.timeBaseMismatch])                  // still a free time base
    m.timeBase = .clip(speed: 1, bpm: 120, beatOffsetSeconds: 0, countInSeconds: 2)
    XCTAssertEqual(v(m), [.missing(.beatSync, neededBy: "clip")])
    XCTAssertEqual(MotifValidator.validate(m, instrument: .guitar6, media: [.beatSync]), [])
}
func testRampLimitAndSettingRange() {
    var m = Fixtures.noteQuiz(); m.timeBase = .metered(tempo: 160, beatsPerBar: 4, beatUnit: 4)
    m.evaluator = SelfEvaluator(settings: .empty); m.progression = CheckedRamp(settings: .empty)     // 160 + 40
    XCTAssertEqual(v(m), [.rampAboveLimit(200)])
    m.timeBase = .standard(.metered); m.endCondition = LapCount(settings: Settings(values: ["laps": .number(100)]))
    XCTAssertEqual(v(m), [.settingOutOfRange(kind: "lapCount", key: "laps")])
}
```

---

### Task 14: Seed codec

**Files:**
- Create: `Packages/PracticeModel/Sources/PracticeModel/SeedCodec.swift`, `Packages/PracticeModel/Tests/PracticeModelTests/SeedCodecTests.swift`

**Interfaces — Consumes:** `Routine`, `Slot`, `Motif`, `MotifLibrary` (Task 12), `PartRegistry`, `PartBox` (Task 6), `MotifValidator` (Task 13), `ChordQuality` (Task 3).

**Interfaces — Produces:**

```swift
public struct MotifRecord: Equatable, Codable, Sendable {      // a motif as data
    public let id: UUID
    public let name: String
    public let timeBase: TimeBase
    public let prompt, response, evaluator, progression, endCondition, selector: PartBox
    public let pool: Pool
    public init(_ motif: Motif)
    public func motif(registry: PartRegistry, id: UUID, contentVersion: Int) throws -> Motif
}
public struct SeedDocument: Equatable, Codable, Sendable {
    public let formatVersion: Int
    public let routine: Routine
    public let motifs: [MotifRecord]
    public let customChordQualities: [ChordQuality]
    public init(formatVersion: Int, routine: Routine, motifs: [MotifRecord], customChordQualities: [ChordQuality])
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
}
public struct SeedCodec: Sendable {
    public static let formatVersion: Int              // 1
    public static let prefix: String                  // "MT1."
    public init(registry: PartRegistry, maximumCharacters: Int = 20_000)
    public func encode(routine: Routine, library: MotifLibrary) throws -> String
    public func decode(_ seed: String, newID: () -> UUID = { UUID() }) throws -> SeedImport
    public func pack(_ document: SeedDocument) throws -> String
    public func unpack(_ seed: String) throws -> SeedDocument
}
```

**Rules.**

- `pack`: `JSONEncoder` with `.sortedKeys`, then `(data as NSData).compressed(using: .zlib)`, then base64 with `+` to `-`, `/` to `_`, and no `=`. The result has the prefix `MT1.`.
- `unpack`: remove white space and line breaks at both ends. A string with no `MT1.` prefix, bad base64, bad compression, or bad JSON throws `notASeed`. Read `formatVersion` first, from a struct with that one field. If it is more than 1, throw `newerFormat`.
- `encode`:
  1. Take each distinct motif that a slot of the routine uses. A slot whose motif is not in the library throws `missingMotif`.
  2. Collect each chord quality with `isCustom` that a chord target of those motifs uses, once each.
  3. Pack the document. If the string has more characters than the maximum, throw `tooLarge` with the name of the motif whose `MotifRecord` gives the longest JSON.
- `decode`:
  1. Unpack. Build each motif with a new id from `newID` and the content version 1. A `RegistryError.unknownPart` becomes `SeedError.unknownPart`.
  2. For a clip target with the source `localFile` or `recordedTake`, give the `MediaRef` a new id. The name, the length, and the loop points stay. This is the placeholder of the design. A `youTube` ref stays as it is.
  3. Give the routine and each slot a new id. Point each slot to the new id of its motif.
  4. Validate the effective motif of each slot with `media: []` and collect the issues. Issues do not stop the import. The receiver sees them in the builder.
- The seed never contains a content version, because `MotifRecord` has no such field.

**Tests (`SeedCodecTests`):** `setUp` builds a library with `Fixtures.noteQuiz()` at content version 5, and a routine "Mon" with two slots for it. The second slot has `baseValue: 8` and a `duration` end condition. `codec` uses `Fixtures.registry()`.

```swift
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
func testBadInput() {                                                // Review Focus 4
    for bad in ["", "hello", "MT1.", "MT1.!!!!", "MT2.abcd"] {
        XCTAssertThrowsError(try codec.decode(bad), bad) { XCTAssertEqual($0 as? SeedError, .notASeed) }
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
```

---

## Not in This Plan

These parts of the design belong to a later plan of the series.

| Design section | Plan |
|---|---|
| `RoutineRunner`, `Clock`, `Transport`, pause, the "more" button, extra attempts | 2 |
| `DetectorEvaluator`, `ChoiceEvaluator`, `ImprovEvaluator`, scoring | 2 |
| The self-grade tap timing, listen back, the mic rule, the check at the start of a run | 2 |
| When an attempt counts for the streak; presets | 2 |
| Rhythm pattern, swing, click pattern, gap click, harmonic context | 2 |
| `RunRecord`, `AttemptRecord`, `isExtra`, streak, trends, the `ItemStats` adapter, version markers | 3 |
| `MediaLibrary`, `MediaSource`, audio files, recorded snippets, views, the builder form | 4 |
| `YouTubeSource` | 5 |
