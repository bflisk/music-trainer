# Slice 1 Detection Probe Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking. The Orchestrator Instructions section replaces every "run the test" step of that skill, because this machine has no Swift compiler.

**Goal:** Build an iPhone app that listens to a guitar, shows the detected note, interval, or chord, and records how long each detection took.

**Architecture:** A Swift package named `DetectorKit` holds all logic and imports only Foundation. A thin SwiftUI app shell holds the mic input and the screen. All code is written on Windows with no compiler. A `build.sh` script on the Mac builds, runs the unit tests, and writes logs that return through git.

**Tech Stack:** Swift 5.9 in Swift 5 language mode, SwiftUI, AVFoundation, XCTest, XcodeGen, iOS 17.

**Spec:** `docs/superpowers/specs/2026-11-30-slice-1-detection-probe.md`. Read it before any task.

## Global Constraints

- No Swift toolchain exists on this machine. Do not install one. Do not try to compile or run Swift here.
- `DetectorKit` imports only `Foundation`. Its tests import only `XCTest` and `DetectorKit`.
- Minimum version: iOS 17. iPhone only. Landscape only.
- Swift 5 language mode in every target. Do not use Swift 6 strict concurrency features.
- Every public type in `DetectorKit` has an explicit `public init` that takes all stored properties in declaration order.
- Every number comes from `Parameters`. No task hardcodes a number that the spec names.
- Note names use sharps only: `C C# D D# E F F# G G# A A# B`.
- All times inside `DetectorKit` are sample indexes (`Int`) or milliseconds (`Double`).
- An implementer changes only the files in its task. An implementer does not commit.
- Shell scripts use LF line endings.

## Decisions Made in This Plan

The spec left these points open. The plan decides them. The owner can change them.

- **Two results per event.** Each event stores a fast result and a slow result, each with its own algorithm time, total time, and correction count. The screen shows the slow result if it has two or more note names. Otherwise the screen shows the fast result.
- **Mono tests use the fast result. Poly tests use the slow result.** Ringing notes change the slow result often. They must not count against the monophonic pass values.
- **`E5` against `E + perfect fifth`.** Exactly two sounding notes a fifth apart show `E + perfect fifth`. Three or more sounding notes with only a root and a fifth show `E5`.
- **Test item evaluation.** The app scores a single item when the event ends, or 600 ms after the onset, whichever comes first.
- **Speed run end.** A speed run ends when 2000 ms pass with no new onset.
- **Frame.** A frame is a hop of 256 samples. The engine cuts the input into hops itself, so the buffer size that iOS delivers does not change the results.
- **Mic input.** The shell uses `AVAudioSinkNode`, not `installTap`. A tap delivers buffers of about 100 ms, which makes the total time useless.
- **Slow detector algorithm.** Harmonic summation with iterative removal (see Task 6).

## Review Focus

Each line names an input that the spec does not mention. The owning task has a test for it.

1. **A sample rate that is not 48 kHz** (a USB interface at 44.1 kHz). The detectors must use the real rate. Test in Task 5.
2. **Buffers of an unexpected size** (iOS delivers 512 or 1024 frames, or an odd count). The engine must give identical results. Test in Task 7.
3. **Digital silence and bad samples** (all zeros, or NaN). The level must clamp at -120 dB with no crash and no event. Tests in Task 2 and Task 7.
4. **A pitch outside the guitar range** (60 Hz mains hum, or a note lower than E2). The fast detector must return no pitch instead of a wrong note. Test in Task 5.
5. **A calibration with one string far off** (a wrong string, or 40 cents flat). The tuning offset must ignore that string. Test in Task 8.

The device checklist in Gate C covers three conditions that no unit test can reach: a denied mic permission, a route change during use, and a phone call interruption.

---

## Orchestrator Instructions

The orchestrator is the session model, Fable. The orchestrator does not write task code. It dispatches agents, reviews their reports, commits, and runs the gates with the owner.

### Models

| Work | Model | Reason |
|---|---|---|
| Orchestration, gate log analysis, final interface check | `fable` (the session) | Cross-task judgment |
| Tasks 5, 6, 7, 12 | `opus` | Signal processing, the event state machine, and uncompiled Apple audio API code |
| Tasks 1, 2, 3, 4, 8, 10, 13, 14 | `sonnet` | Clear interfaces, moderate logic |
| Tasks 9, 11 | `haiku` | Data tables and string formatting |
| Static review of every task | `sonnet`, fresh context | A second reader that acts as the compiler |
| Fix agents after a gate | Same model as the task that owns the file | |

If a `haiku` or `sonnet` agent fails the static review twice on one task, dispatch that task again one model higher.

### Dispatch order

Dispatch every task of one wave in a single message, so that the agents work in parallel. The tasks of one wave touch different files.

| Wave | Tasks | Then |
|---|---|---|
| 1 | 1 | |
| 2 | 2, 3, 9, 11 | **Gate 0** |
| 3 | 4, 5, 6, 10 | |
| 4 | 7, 8 | **Gate A** |
| 5 | 12 | |
| 6 | 13 | |
| 7 | 14 | **Gate B**, then **Gate C** |

### Before Wave 1

1. Make sure that the working tree is clean.
2. Create the branch `slice-1-detection-probe` from `develop`.

### The brief for each implementer

Give each implementer these items, and nothing from this conversation:

- The path of this plan and the number of its task.
- The path of the spec.
- The instruction to read the Global Constraints, the Decisions, and Task 1's Interfaces block before it writes.
- This text: "No Swift compiler exists here. Do not try to build or run. Write the tests first, then the code. Then trace each test assertion by hand against your code and report any assertion that you cannot confirm. Do not commit."

### The cycle for each task

1. Dispatch the implementer.
2. Dispatch a fresh `sonnet` reviewer with the task text and the changed files. The reviewer acts as the compiler. It makes sure that:
   - Every symbol that the code uses exists in the file or in an Interfaces block, with the same name and types.
   - Every public type has a public init.
   - The package files import only Foundation.
   - The numbers in the tests are correct by hand calculation.
   - The code obeys the spec and the task.
3. If the reviewer reports problems, send them to the implementer with SendMessage. Repeat step 2 once.
4. Commit the files of the task: `git add <files>` and `git commit -m "feat(slice1): task N <name>"`.
5. Mark the checkboxes of the task in this plan.

### The gates

A gate is the only moment when a compiler sees the code. At each gate, stop and give the owner these instructions:

1. Push the branch from Windows: `git push -u origin slice-1-detection-probe`.
2. On the Mac, pull the branch.
3. On the Mac, run `./build.sh`.
4. On the Mac, run `git add build-logs && git commit -m "logs" && git push`.

Then pull here and read the three files in `build-logs/`.

- **Gate 0 (after Wave 2).** Purpose: prove the pipeline early. Pass: `xcodegen.log` has no error, `app-build.log` ends with `BUILD SUCCEEDED`, and `kit-test.log` shows that the tests of Tasks 1, 2, 3, 9, and 11 pass.
- **Gate A (after Wave 4).** Pass: every `DetectorKit` test passes.
- **Gate B (after Wave 7).** Pass: `app-build.log` ends with `BUILD SUCCEEDED` and every test passes.
- **Gate C (device).** The owner opens `MusicTrainerProbe.xcodeproj` in Xcode, sets the signing team, and installs the app on the iPhone. The owner then does the device checklist at the end of this plan.

### The fix loop

- Group the errors in the logs by file. Dispatch one fix agent per file, with the exact error lines.
- A compile error is a plain fix. A failed test assertion needs a decision first: the orchestrator decides whether the test or the code is wrong before it dispatches.
- If a detector test fails because of a threshold, change the value in `Parameters` and state the change in the commit message. Do not weaken the assertion.
- After the fixes, repeat the gate. Expect two to four rounds at Gate 0 and Gate B.

### Stop and ask the owner

- A gate fails three rounds in a row on the same error.
- A fix needs a change to the spec.
- A task needs a file that belongs to another task of the same wave.

---

## File Structure

```
project.yml                     XcodeGen project description
build.sh                        Mac build and test script
.gitignore  .gitattributes
build-logs/                     kit-test.log, xcodegen.log, app-build.log
Packages/DetectorKit/
  Package.swift
  Sources/DetectorKit/
    Parameters.swift            every named parameter
    Note.swift                  pitch, names, frequency
    Models.swift                shared value types
    DSP.swift                   level, window, FFT
    Naming.swift                interval and chord names
    OnsetDetector.swift
    FastPitchDetector.swift     YIN
    SlowPitchDetector.swift     harmonic summation
    DetectionEngine.swift       event state machine
    CalibrationSession.swift    six-string step
    TestList.swift              the fixed test items
    SequenceMatcher.swift       speed test comparison
    TestRunner.swift            prompted test mode logic
    TestSummary.swift           pass values against results
    History.swift               entries and the 500-entry store
    CSVExporter.swift
    WAVFile.swift               encode and decode
    Timing.swift                total time calculation
  Tests/DetectorKitTests/
    Synth.swift                 synthetic plucked strings
    <one test file per source file>
App/
  ProbeApp.swift                entry point
  AudioInput.swift              session, engine, sink node
  AppModel.swift                state and wiring
  Views/RootView.swift
  Views/CalibrationView.swift
  Views/DetectionView.swift
  Views/HistoryBarView.swift
  Views/TopBarView.swift
  Views/SummaryView.swift
```

---

### Task 1: Scaffold and core types

**Files:**
- Create: `project.yml`, `build.sh`, `.gitignore`, `.gitattributes`, `build-logs/.gitkeep`
- Create: `Packages/DetectorKit/Package.swift`
- Create: `Packages/DetectorKit/Sources/DetectorKit/Parameters.swift`, `Note.swift`, `Models.swift`
- Create: `App/ProbeApp.swift` (placeholder)
- Test: `Packages/DetectorKit/Tests/DetectorKitTests/NoteTests.swift`

**Interfaces (Produces).** Every later task uses these exact declarations.

```swift
// Parameters.swift
public struct Parameters: Equatable, Sendable {
    public var hopSize = 256
    public var stableFrameCount = 3
    public var onsetGroupWindowMs = 80.0
    public var dashMarginDb = 6.0
    public var dashHoldHops = 5
    public var silenceSeconds = 1.0
    public var defaultNoiseFloorDb = -60.0
    public var minNoiseFloorDb = -90.0
    public var onsetRiseDb = 3.0
    public var onsetLookbackHops = 8          // measured: the smallest value with no false onset on low notes
    public var onsetRefractoryMs = 40.0
    public var fastWindowLong = 2048
    public var fastWindowShort = 1024
    public var fastMinWindow = 512            // engine: smallest post-onset window for the fast path
    public var fastLongBelowHz = 110.0        // A2
    public var yinThreshold = 0.15
    public var minFrequencyHz = 70.0
    public var maxFrequencyHz = 1400.0
    public var slowWindow = 8192
    public var slowMinWindow = 5120           // engine: post-onset samples before the slow path runs
    public var slowHopInterval = 1
    public var slowMinMidi = 40               // E2
    public var slowMaxMidi = 88               // E6
    public var slowHarmonicCount = 8
    public var slowHarmonicDecay = 0.84
    public var slowHarmonicToleranceRatio = 0.03
    public var slowRelativeSalience = 0.15    // Task 6 measured: 0.35 loses chord notes
    public var slowMinFundamentalRatio = 0.05 // Task 6 added: rejects a candidate with a very weak fundamental
    public var slowMaxNotes = 6
    public var stringLevelWindowMs = 100.0
    public var calibrationMaxOffsetCents = 100.0
    public var evaluationDelayMs = 600.0
    public var speedRunEndGapMs = 2000.0
    public var historyLimit = 500
    public var passCorrectFraction = 0.95
    public var passCorrectionRate = 0.05
    public var passAlgorithmTimeMs = 40.0
    public var passPercentile = 0.95
    public init() {}
}

// Note.swift
public struct Note: Hashable, Comparable, Codable, Sendable {
    public let midi: Int
    public init(midi: Int)
    public init?(name: String)                 // "E2", "G#3"
    public var pitchClass: Int { get }         // 0 = C
    public var octave: Int { get }             // midi / 12 - 1
    public var pitchClassName: String { get }  // "G#"
    public var name: String { get }            // "G#3"
    public func frequency(offsetCents: Double = 0) -> Double
    public static func nearest(toFrequency: Double, offsetCents: Double = 0)
        -> (note: Note, cents: Double)
    public static let pitchClassNames: [String]
}

// Models.swift
public enum DetectionKind: String, Codable, Sendable { case note, interval, chord }

public struct Detection: Equatable, Sendable {
    public var notes: [Note]           // line 1, sorted low to high
    public var kind: DetectionKind
    public var name: String            // line 2
    public var centsOffset: Double?    // fast path only
    public var rawLine: String { get } // names joined by one space
}

public struct PathResult: Equatable, Sendable {
    public var detection: Detection
    public var decisionSample: Int     // last sample that the first stable decision needed
    public var algorithmTimeMs: Double
    public var correctionCount: Int
}

public struct DetectionEvent: Equatable, Identifiable, Sendable {
    public let id: Int
    public let onsetSample: Int
    public var fast: PathResult?
    public var slow: PathResult?
    public var endSample: Int?
    public var holdTimeMs: Double?
    public var displayedPath: PathResult? { get }  // slow if slow.detection.kind != .note, else fast ?? slow
    public var displayed: Detection? { get }
    public var corrected: Bool { get }             // displayedPath.correctionCount > 0
}

public enum EngineUpdate: Equatable, Sendable {
    case started(DetectionEvent)   // the event got its first stable label
    case updated(DetectionEvent)   // a path arrived or changed
    case ended(DetectionEvent)     // the dash returned, or a new event replaced it
}

public struct Calibration: Equatable, Codable, Sendable {
    public var tuningOffsetCents: Double
    public var noiseFloorDb: Double
    public var stringLevelsDb: [Double]   // 6 values, low E first
    public static let uncalibrated: Calibration  // 0, defaultNoiseFloorDb, six zeros
}

public struct SessionInfo: Equatable, Sendable {
    public var sampleRate: Double
    public var bufferFrames: Int
    public var inputDelayMs: Double
    public var inputName: String
}

public enum EntryMode: String, Codable, Sendable { case calibration, free, test }

public struct TestResult: Equatable, Sendable {
    public var testNumber: Int
    public var itemIndex: Int
    public var expected: String
    public var nameCorrect: Bool
    public var notesCorrect: Bool?
    public var redoCount: Int
    public var superseded: Bool
}

public struct SpeedRunResult: Equatable, Sendable {
    public var itemIndex: Int
    public var bpm: Int
    public var expectedCount: Int
    public var matched: Int
    public var extra: Int
    public var missing: Int
}
```

- [x] **Step 1: Write `NoteTests.swift`.**

```swift
XCTAssertEqual(Note(name: "E2")?.midi, 40)
XCTAssertEqual(Note(name: "G#3")?.midi, 56)
XCTAssertNil(Note(name: "H2"))
XCTAssertEqual(Note(midi: 40).name, "E2")
XCTAssertEqual(Note(midi: 56).pitchClassName, "G#")
XCTAssertEqual(Note(midi: 40).frequency(), 82.407, accuracy: 0.01)
XCTAssertEqual(Note(midi: 69).frequency(), 440.0, accuracy: 0.001)
let n = Note.nearest(toFrequency: 440.0)
XCTAssertEqual(n.note.midi, 69); XCTAssertEqual(n.cents, 0, accuracy: 0.01)
// 445.11 Hz is A4 plus 20 cents. With a +20 cent offset it reads as 0.
XCTAssertEqual(Note.nearest(toFrequency: 445.11, offsetCents: 20).cents, 0, accuracy: 0.1)
// displayedPath rule
// fast = note A, slow = chord  -> displayed is slow
// fast = note A, slow = note A -> displayed is fast
// fast = nil,    slow = note A -> displayed is slow
```

- [x] **Step 2: Write `Parameters.swift`, `Note.swift`, and `Models.swift`** from the Interfaces block. `frequency` is `440 * 2^((midi - 69) / 12) * 2^(offsetCents / 1200)`. `nearest` removes the offset before it rounds.

- [x] **Step 3: Write `Package.swift`.**

```swift
// swift-tools-version:5.9
import PackageDescription
let package = Package(
    name: "DetectorKit",
    platforms: [.iOS(.v17), .macOS(.v13)],
    products: [.library(name: "DetectorKit", targets: ["DetectorKit"])],
    targets: [
        .target(name: "DetectorKit"),
        .testTarget(name: "DetectorKitTests", dependencies: ["DetectorKit"]),
    ],
    swiftLanguageVersions: [.v5]
)
```

- [x] **Step 4: Write `project.yml`.**

```yaml
name: MusicTrainerProbe
options:
  bundleIdPrefix: com.example
  deploymentTarget:
    iOS: "17.0"
packages:
  DetectorKit:
    path: Packages/DetectorKit
targets:
  MusicTrainerProbe:
    type: application
    platform: iOS
    sources: [App]
    dependencies:
      - package: DetectorKit
    settings:
      base:
        SWIFT_VERSION: "5.0"
        TARGETED_DEVICE_FAMILY: "1"
        PRODUCT_BUNDLE_IDENTIFIER: com.example.MusicTrainerProbe
    info:
      path: App/Info.plist
      properties:
        NSMicrophoneUsageDescription: The app listens to the guitar to detect notes.
        UISupportedInterfaceOrientations:
          - UIInterfaceOrientationLandscapeLeft
          - UIInterfaceOrientationLandscapeRight
        UIFileSharingEnabled: true
        LSSupportsOpeningDocumentsInPlace: true
        UILaunchScreen: {}
schemes:
  MusicTrainerProbe:
    build:
      targets:
        MusicTrainerProbe: all
    run:
      config: Release
```

- [x] **Step 5: Write `build.sh`.** The file names are fixed, so each run overwrites the last logs.

```bash
#!/bin/bash
set -u
cd "$(dirname "$0")"
mkdir -p build-logs
(cd Packages/DetectorKit && swift test 2>&1) > build-logs/kit-test.log
echo "kit tests exit: $?" >> build-logs/kit-test.log
xcodegen generate > build-logs/xcodegen.log 2>&1
xcodebuild -project MusicTrainerProbe.xcodeproj -scheme MusicTrainerProbe \
  -destination 'generic/platform=iOS' -quiet CODE_SIGNING_ALLOWED=NO build \
  > build-logs/app-build.log 2>&1
if [ $? -eq 0 ]; then echo "BUILD SUCCEEDED" >> build-logs/app-build.log
else echo "BUILD FAILED" >> build-logs/app-build.log; fi
tail -n 5 build-logs/*.log
```

- [x] **Step 6: Write the support files.**
  - `.gitattributes`: `*.sh text eol=lf`
  - `.gitignore`: `*.xcodeproj`, `.build/`, `DerivedData/`, `.swiftpm/`, `App/Info.plist`, `.DS_Store`
  - `App/ProbeApp.swift`: a `@main` SwiftUI app that shows `Text("hop \(Parameters().hopSize)")`. It proves that the app links the package.

- [x] **Step 7: Report.** The orchestrator also runs `git update-index --chmod=+x build.sh` before the commit.

---

### Task 2: DSP utilities and the test synthesizer

**Files:**
- Create: `Sources/DetectorKit/DSP.swift`
- Create: `Tests/DetectorKitTests/Synth.swift`, `Tests/DetectorKitTests/DSPTests.swift`

**Interfaces:**
- Consumes: `Note`.
- Produces:

```swift
public enum DSP {
    public static func rmsDb(_ samples: [Float]) -> Double   // clamps to -120...0, NaN samples count as 0
    public static func hann(_ n: Int) -> [Float]
}
public final class FFT {
    public init(size: Int)                                   // power of two
    public let size: Int
    public func magnitudes(_ input: [Float]) -> [Float]      // applies Hann, returns size / 2 values
}

// Tests only (internal to the test target)
enum Synth {
    static func silence(seconds: Double, sampleRate: Double, noiseDb: Double = -70) -> [Float]
    static func pluck(note: Note, seconds: Double, sampleRate: Double,
                      amplitude: Float = 0.3, decayPerSecond: Double = 3.0,
                      harmonics: Int = 8, centsOffset: Double = 0,
                      fundamentalGain: Float = 1.0) -> [Float]
    static func sine(hz: Double, seconds: Double, sampleRate: Double, amplitude: Float) -> [Float]
    static func mix(_ signals: [[Float]]) -> [Float]         // sample sum, length of the longest
    static func concat(_ signals: [[Float]]) -> [Float]
    static func delayed(_ signal: [Float], bySeconds: Double, sampleRate: Double) -> [Float]
}
```

- [x] **Step 1: Write `Synth.swift`.** `pluck` sums harmonics `k = 1...harmonics`. Harmonic `k` has the amplitude `amplitude / k`, times `fundamentalGain` for `k = 1`. Every harmonic decays as `exp(-decayPerSecond * t)`. `silence` makes noise with a fixed-seed linear congruential generator, so that every run gives the same samples.

- [x] **Step 2: Write `DSPTests.swift`.**

```swift
XCTAssertEqual(DSP.rmsDb([Float](repeating: 0, count: 256)), -120)
XCTAssertEqual(DSP.rmsDb([Float](repeating: .nan, count: 256)), -120)
XCTAssertEqual(DSP.rmsDb(Synth.sine(hz: 440, seconds: 0.1, sampleRate: 48000, amplitude: 1.0)), -3.01, accuracy: 0.1)
// A 1000 Hz sine at 48 kHz in an FFT of 8192: the peak bin is round(1000 / (48000 / 8192)) = 171.
let mags = FFT(size: 8192).magnitudes(Array(Synth.sine(hz: 1000, seconds: 0.2, sampleRate: 48000, amplitude: 0.5).prefix(8192)))
XCTAssertEqual(mags.count, 4096)
XCTAssertEqual(mags.indices.max(by: { mags[$0] < mags[$1] }), 171)
```

- [x] **Step 3: Write `DSP.swift`.** `FFT` is an iterative radix-2 transform. It computes the Hann window and the twiddle factors once in `init`.

- [x] **Step 4: Trace the assertions by hand and report.**

---

### Task 3: Naming

**Files:**
- Create: `Sources/DetectorKit/Naming.swift`
- Test: `Tests/DetectorKitTests/NamingTests.swift`

**Interfaces:**
- Consumes: `Note`, `Detection`, `DetectionKind`.
- Produces: `public enum Naming { public static func describe(_ notes: [Note], centsOffset: Double? = nil) -> Detection }`. It sorts the notes. It requires at least one note.

**Rules.** Count the distinct pitch classes.

- **One:** kind `.note`. The name is the pitch class name.
- **Two:** kind `.interval`. The name is `"<lowest pitch class> + <interval>"`. The interval is the distance in semitones from the lowest note to the other pitch class, modulo 12. Exception: if three or more notes sound and the distance is 7, the name is `"<lowest pitch class>5"`.
- **Three or more:** kind `.chord`. Find a root and a table entry whose pitch class set equals the played set exactly. If several match, prefer the root that equals the bass. Then prefer the earlier table entry. The name is `"<root> <quality>"`, plus `" / <bass>"` if the bass is not the root. With no match, the name is `"unknown"`.

Interval names by semitones 1 to 11: `minor second`, `major second`, `minor third`, `major third`, `perfect fourth`, `tritone`, `perfect fifth`, `minor sixth`, `major sixth`, `minor seventh`, `major seventh`.

Chord table, in order: `major` {0,4,7}, `minor` {0,3,7}, `diminished` {0,3,6}, `augmented` {0,4,8}, `sus2` {0,2,7}, `sus4` {0,5,7}, `dominant 7` {0,4,7,10}, `major 7` {0,4,7,11}, `minor 7` {0,3,7,10}.

- [x] **Step 1: Write `NamingTests.swift`.** Build notes with `Note(name:)!`.

| Notes | Kind | Name |
|---|---|---|
| E2 | note | `E` |
| E2 E3 | note | `E` |
| E2 B2 | interval | `E + perfect fifth` |
| E2 B2 E3 | interval | `E5` |
| B2 E3 | interval | `B + perfect fourth` |
| A2 C#3 | interval | `A + major third` |
| E2 G#2 E3 | interval | `E + major third` |
| E2 B2 E3 G#3 B3 E4 | chord | `E major` |
| G2 C3 E3 | chord | `C major / G` |
| A2 E3 A3 C4 E4 | chord | `A minor` |
| C3 D3 G3 | chord | `C sus2` |
| G2 C3 D3 | chord | `G sus4` |
| G2 B2 D3 F3 | chord | `G dominant 7` |
| C3 E3 G3 B3 | chord | `C major 7` |
| A2 C3 E3 G3 | chord | `A minor 7` |
| C3 C#3 D3 | chord | `unknown` |

Also assert `Naming.describe([E3, E2]).rawLine == "E2 E3"`.

- [x] **Step 2: Write `Naming.swift`.**
- [x] **Step 3: Trace every table row by hand and report.**

---

### Task 4: Onset detector

**Files:**
- Create: `Sources/DetectorKit/OnsetDetector.swift`
- Test: `Tests/DetectorKitTests/OnsetDetectorTests.swift`

**Interfaces:**
- Consumes: `Parameters`, `DSP.rmsDb`, `Synth`.
- Produces:

```swift
public struct OnsetDetector {
    public init(sampleRate: Double, noiseFloorDb: Double, parameters: Parameters)
    public private(set) var currentLevelDb: Double
    /// `hop` has exactly parameters.hopSize samples. Returns the onset sample, or nil.
    public mutating func process(hop: [Float], hopStartSample: Int) -> Int?
}
```

**Rule.** An onset occurs at `hopStartSample` if all three conditions hold:

1. The level of the hop is at least `noiseFloorDb + dashMarginDb`.
2. The level is at least `onsetRiseDb` more than the highest level of the previous `onsetLookbackHops` hops. (Changed from "lowest": the level of one hop ripples on a low note.)
3. At least `onsetRefractoryMs` passed since the last onset.

- [x] **Step 1: Write `OnsetDetectorTests.swift`.** Use a helper that cuts a signal into hops of 256 and collects the onsets. Sample rate 48000, noise floor -70.
  - `silence(0.5) + pluck(A3, 1.0)` gives exactly 1 onset, within 512 samples of 24000.
  - `silence(0.5) + pluck(A3, 0.083, decayPerSecond: 40) + pluck(C4, 0.5)` gives exactly 2 onsets. The fast decay is necessary: a synthetic pluck has no pick attack, so two notes of equal level in a row show no level rise.
  - 1 second of zeros gives 0 onsets, and `currentLevelDb == -120`.
  - `silence(1.0, noiseDb: -70)` gives 0 onsets.
- [x] **Step 2: Write `OnsetDetector.swift`.**
- [x] **Step 3: Trace the assertions by hand and report.**

---

### Task 5: Fast pitch detector

**Files:**
- Create: `Sources/DetectorKit/FastPitchDetector.swift`
- Test: `Tests/DetectorKitTests/FastPitchDetectorTests.swift`

**Interfaces:**
- Consumes: `Parameters`, `Synth`, `Note`.
- Produces:

```swift
public struct FastPitchDetector {
    public init(parameters: Parameters)
    /// YIN on one window. Returns the frequency in Hz, or nil.
    public func estimate(window: [Float], sampleRate: Double) -> Double?
    /// `tail` has exactly parameters.fastWindowLong samples, newest last.
    public func estimate(tail: [Float], sampleRate: Double) -> Double?
}
```

**Algorithm, `estimate(window:)`.** Standard YIN:

1. Compute the difference function for lags up to half the window.
2. Compute the cumulative mean normalized difference.
3. Take the first lag in the range `sampleRate / maxFrequencyHz ... sampleRate / minFrequencyHz` where the value is less than `yinThreshold`. Move to the local minimum that follows.
4. Refine the lag with parabolic interpolation. Return `sampleRate / lag`.
5. Return nil if no lag passes, or if the window RMS is 0.

**Algorithm, `estimate(tail:)`.** Run `estimate(window:)` on the last `fastWindowShort` samples. If the result is not nil and is at least `fastLongBelowHz`, return it. Otherwise return the result for the whole tail.

- [x] **Step 1: Write `FastPitchDetectorTests.swift`.** Each case takes samples 4800..<6848 of a `pluck` of 0.5 seconds as the tail.
  - For each of E2, A2, D3, G3, B3, E4, A4, E5 at 48000 Hz: `Note.nearest(toFrequency:)` gives the note, with cents inside ±10.
  - Review Focus 1: A2 at a sample rate of 44100 gives A2, with cents inside ±10.
  - `pluck(A3, centsOffset: 20)` gives cents of 20 ± 5.
  - Review Focus 4: `sine(hz: 60, amplitude: 0.3)` gives nil.
  - A tail of zeros gives nil. `silence(noiseDb: -70)` gives nil.
- [x] **Step 2: Write `FastPitchDetector.swift`.**
- [x] **Step 3: Trace the E2 case and the 60 Hz case by hand and report.**

---

### Task 6: Slow pitch detector

**Files:**
- Create: `Sources/DetectorKit/SlowPitchDetector.swift`
- Test: `Tests/DetectorKitTests/SlowPitchDetectorTests.swift`

**Interfaces:**
- Consumes: `Parameters`, `FFT`, `Note`, `Synth`, `Naming`.
- Produces:

```swift
public struct SlowPitchDetector {
    public init(parameters: Parameters)
    /// `window` has exactly parameters.slowWindow samples. Returns the notes, low to high.
    public func detect(window: [Float], sampleRate: Double, offsetCents: Double) -> [Note]
}
```

**Algorithm.** Harmonic summation with iterative removal.

1. `mags = fft.magnitudes(window)`. If the largest magnitude is 0, return `[]`.
2. For each MIDI number from `slowMinMidi` to `slowMaxMidi`, compute a salience. The salience is the sum over `k = 1...slowHarmonicCount` of `slowHarmonicDecay^(k-1) * peak(k * f0)`. `f0` is `Note(midi).frequency(offsetCents:)`. `peak(f)` is the largest magnitude in the bins from `floor(f * (1 - tol) / binHz)` to `ceil(f * (1 + tol) / binHz)`, where `tol` is `slowHarmonicToleranceRatio`. Skip a harmonic at or past the Nyquist frequency.
3. Take the candidate with the largest salience. Call its salience `first` on the first round.
4. Stop if the salience is less than `slowRelativeSalience * first`, or if `slowMaxNotes` notes are accepted.
5. Accept the note. Set to 0 every bin that step 2 read for this note, plus 2 more bins on each side.
6. Repeat from step 2.

This removal erases a note that sits on a harmonic of a lower note, for example an octave. The spec accepts this weakness.

- [x] **Step 1: Write `SlowPitchDetectorTests.swift`.** Each case uses samples 2400..<10592 of a signal of 0.5 seconds at 48000 Hz, with an offset of 0.
  - `pluck(E3)` gives `[E3]`.
  - `pluck(E2)` gives `[E2]`.
  - `pluck(E2, fundamentalGain: 0.1)` gives `[E2]`. A phone mic is weak at 82 Hz.
  - `mix(A2, E3)` gives `[A2, E3]`.
  - `mix(A2, C#3)` gives `[A2, C#3]`.
  - `mix(E2, B2, E3, G#3, B3, E4)`: `Naming.describe(result).name == "E major"`.
  - `mix(A2, A3)`: the result contains A2, and the name is `"A"`.
  - A window of zeros gives `[]`.
- [x] **Step 2: Write `SlowPitchDetector.swift`.**
- [x] **Step 3: Trace the E3 case and the weak-fundamental case by hand and report.** State the computed salience of the true note and of its nearest rival.

---

### Task 7: Detection engine

**Files:**
- Create: `Sources/DetectorKit/DetectionEngine.swift`
- Test: `Tests/DetectorKitTests/DetectionEngineTests.swift`

**Interfaces:**
- Consumes: `OnsetDetector`, `FastPitchDetector.estimate(tail:sampleRate:)`, `SlowPitchDetector.detect`, `Naming.describe`, `Note.nearest`, the Task 1 models.
- Produces:

```swift
public final class DetectionEngine {
    public init(sampleRate: Double, parameters: Parameters, calibration: Calibration)
    public private(set) var samplesProcessed: Int
    public var currentLevelDb: Double { get }
    /// Accepts any number of samples. Cuts them into hops internally.
    public func process(_ samples: [Float]) -> [EngineUpdate]
}
```

**State machine.** The engine keeps the last `slowWindow` samples, starting as zeros. It handles one hop at a time.

1. Append the hop. Ask the onset detector for an onset.
2. **On an onset.**
   - With no active event: start an event with the next id.
   - With an active event and the onset inside `onsetGroupWindowMs` of its onset: ignore the onset.
   - Otherwise: end the active event with `endSample` equal to the onset, then start a new event.
   - Starting an event resets both stability counters.
3. **Fast path, while an event is active.** Estimate the pitch on the last `fastWindowLong` samples. Map it with `Note.nearest(toFrequency:offsetCents: calibration.tuningOffsetCents)`. A nil estimate resets the counter. After `stableFrameCount` hops in a row with the same note:
   - If `event.fast` is nil: set it. `decisionSample` is the end of this hop. `algorithmTimeMs` is `(decisionSample - onsetSample) / sampleRate * 1000`. `centsOffset` is the mean of the cents over those hops.
   - If the note differs from `event.fast`: replace the detection and add 1 to `correctionCount`. Keep the first `decisionSample` and `algorithmTimeMs`.
4. **Slow path, while an event is active.** Every `slowHopInterval` hops, detect on the last `slowWindow` samples. An empty result resets the counter. After `stableFrameCount` results in a row with the same note list, set or replace `event.slow` by the same rules as step 3, with `centsOffset` nil.
5. **Updates.** Emit `.started` when the event gets its first path. Emit `.updated` for every later change of a path.
6. **End.** After `dashHoldHops` hops in a row with a level less than `calibration.noiseFloorDb + dashMarginDb`, end the event with `endSample` equal to the end of the hop.
7. **Ending an event.** If the event has a path, set `holdTimeMs` to the time from the earliest `decisionSample` to `endSample`, and emit `.ended`. If the event has no path, discard it with no update.

- [x] **Step 1: Write `DetectionEngineTests.swift`.** Sample rate 48000. The calibration is `Calibration(tuningOffsetCents: 0, noiseFloorDb: -70, stringLevelsDb: [0,0,0,0,0,0])`.
  - **One note.** `silence(0.5) + pluck(A3, 1.0)`: exactly one `.started`. Its `onsetSample` is within 512 of 24000. After all updates, `fast.detection.notes == [A3]`, `displayed.name == "A"`, and `fast.algorithmTimeMs` is more than 0 and less than 100.
  - **End.** `silence(0.5) + pluck(A3, 0.5, decayPerSecond: 20) + silence(1.0)`: one `.ended`, with `holdTimeMs > 0`.
  - **Two events.** `silence(0.5) + pluck(A3, 0.3, decayPerSecond: 20) + pluck(C4, 0.5)`: the `.started` updates have the ids 0 and 1.
  - **Strum.** Six plucks of E2, B2, E3, G#3, B3, E4, each 1.0 second, delayed by 0, 10, 20, 30, 40, and 50 ms, mixed after `silence(0.5)`: exactly one event. Its final `displayed.name` is `"E major"` and its `displayed.kind` is `.chord`.
  - **Review Focus 2.** Feed the one-note signal in chunks of 256, of 1000, and of 37 samples to three engines. The three update arrays are equal.
  - **Review Focus 3.** 1 second of zeros gives no updates. 1 second of NaN gives no updates and no crash.
- [x] **Step 2: Write `DetectionEngine.swift`.**
- [x] **Step 3: Trace the one-note case and the chunk case by hand and report.**

---

### Task 8: Calibration session

**Files:**
- Create: `Sources/DetectorKit/CalibrationSession.swift`
- Test: `Tests/DetectorKitTests/CalibrationSessionTests.swift`

**Interfaces:**
- Consumes: `OnsetDetector`, `FastPitchDetector.estimate(tail:sampleRate:)`, `DSP.rmsDb`, `Calibration`, `Note`.
- Produces:

```swift
public struct StringCapture: Equatable, Sendable {
    public var stringIndex: Int          // 0 = low E
    public var expected: Note
    public var detected: Note
    public var centsFromExpected: Double // 1200 * log2(f / expected frequency)
    public var levelDb: Double
    public var algorithmTimeMs: Double
    public var onsetSample: Int
}
public enum CalibrationUpdate: Equatable, Sendable {
    case noiseFloorMeasured(Double)
    case stringCaptured(StringCapture)
    case finished(Calibration)
}
public final class CalibrationSession {
    public static let openStrings: [Note]   // midi 40, 45, 50, 55, 59, 64
    public init(sampleRate: Double, parameters: Parameters)
    public var currentStringIndex: Int? { get }  // nil in the silence phase and after the end
    public func process(_ samples: [Float]) -> [CalibrationUpdate]
}
```

**Rules.**

1. **Silence phase.** The noise floor is the RMS level of the first `silenceSeconds`, with a minimum of `minNoiseFloorDb`. Emit `.noiseFloorMeasured`.
2. **String phase.** Wait for an onset. Then wait for `stableFrameCount` hops in a row with the same nearest note. Emit `.stringCaptured`. Any stable pitch advances the step, because the step never blocks.
3. `levelDb` is the highest hop level in the `stringLevelWindowMs` after the onset.
4. The next string needs a new onset.
5. **End.** `tuningOffsetCents` is the median of the `centsFromExpected` values whose absolute value is at most `calibrationMaxOffsetCents`. With no such value, it is 0. Emit `.finished`.

- [x] **Step 1: Write `CalibrationSessionTests.swift`.** Sample rate 48000.
  - `silence(1.0, noiseDb: -70)` then six plucks of the open strings, 1.0 second each, with `centsOffset: 10`: the noise floor is -70 ± 3. Six captures arrive, and each `detected` equals its `expected`. The final `tuningOffsetCents` is 10 ± 3. `stringLevelsDb.count == 6`.
  - Review Focus 5: the same signal with an offset of 0, except the D string at -40 cents: `tuningOffsetCents` is 0 ± 3. The third capture has `centsFromExpected` of -40 ± 5.
  - `currentStringIndex` is nil before the silence ends, 0 after it, and nil after `.finished`.
- [x] **Step 2: Write `CalibrationSession.swift`.**
- [x] **Step 3: Trace the median case by hand and report.**

---

### Task 9: Test list and sequence matcher

**Files:**
- Create: `Sources/DetectorKit/TestList.swift`, `Sources/DetectorKit/SequenceMatcher.swift`
- Test: `Tests/DetectorKitTests/TestListTests.swift`, `Tests/DetectorKitTests/SequenceMatcherTests.swift`

**Interfaces:**
- Consumes: `Note`. The tests also use `Naming.describe` (Task 3).
- Produces:

```swift
public enum TestItemKind: Equatable, Sendable {
    case single(Note)
    case poly([Note])                    // dyad or chord, low to high
    case speedRun([Note], bpm: Int)
}
public struct TestItem: Equatable, Sendable {
    public var testNumber: Int           // 1...4
    public var prompt: String
    public var kind: TestItemKind
    public var stringIndex: Int?         // test 1 only, 0 = low E
}
public enum TestList { public static let items: [TestItem] }

public struct SequenceMatch: Equatable, Sendable {
    public var matched: Int
    public var extra: Int
    public var missing: Int
    public var detectedMatched: [Bool]   // one flag per detected note
}
public enum SequenceMatcher {
    public static func match(expected: [Note], detected: [Note]) -> SequenceMatch
}
```

**Test list content, in this order.**

- **Test 1 (54 items).** For each string from low E to high E, for each fret 0, 5, 12, three items in a row. The pitches are in the table of the spec. Prompt example: `"Low E string, fret 5 (A2)"`. String names: `Low E`, `A`, `D`, `G`, `B`, `High E`.
- **Test 2 (6 items).** The low run is `G2 A2 B2 C3 D3 E3 F#3 G3 F#3 E3 D3 C3 B2 A2 G2`. The high run is the same shape from G4. Order: the low run at 120, 150, 180 bpm, then the high run at 120, 150, 180 bpm. Prompt example: `"G major, low, sixteenth notes, 150 bpm"`.
- **Test 3 (9 items).** Prompt example: `"A2 + C#3 (major third)"`.

  | Place | Third | Fifth | Octave |
  |---|---|---|---|
  | Low | A2 C#3 | A2 E3 | A2 A3 |
  | Middle | G3 B3 | G3 D4 | G3 G4 |
  | High | E4 G#4 | E4 B4 | E4 E5 |

- **Test 4 (10 items).** Prompt example: `"E major, open"`.

  | Chord | Notes |
  |---|---|
  | E major | E2 B2 E3 G#3 B3 E4 |
  | A major | A2 E3 A3 C#4 E4 |
  | D major | D3 A3 D4 F#4 |
  | G major | G2 B2 D3 G3 B3 G4 |
  | C major | C3 E3 G3 C4 E4 |
  | A minor | A2 E3 A3 C4 E4 |
  | E minor | E2 B2 E3 G3 B3 E4 |
  | D minor | D3 A3 D4 F4 |
  | F major, barre fret 1 | F2 C3 F3 A3 C4 F4 |
  | B minor, barre fret 2 | B2 F#3 B3 D4 F#4 |

**Sequence matcher rule.** `matched` is the length of the longest common subsequence. `extra` is `detected.count - matched`. `missing` is `expected.count - matched`. `detectedMatched` marks the detected notes that belong to that subsequence.

- [x] **Step 1: Write the tests.**

```swift
XCTAssertEqual(TestList.items.count, 79)
XCTAssertEqual(TestList.items.filter { $0.testNumber == 1 }.count, 54)
XCTAssertEqual(TestList.items[0].kind, .single(Note(name: "E2")!))
XCTAssertEqual(TestList.items[53].kind, .single(Note(name: "E5")!))
XCTAssertEqual(TestList.items[53].stringIndex, 5)
// items[54] is a speedRun of 15 notes at 120 bpm that starts and ends on G2.
// For every test 4 item, Naming.describe(notes).name equals the chord name before the comma in the prompt.

// SequenceMatcher, with letters as notes:
// expected A B C D, detected A B C D   -> 4, 0, 0
// expected A B C D, detected A C D     -> 3, 0, 1
// expected A B C D, detected A B X C D -> 4, 1, 0, flags [true, true, false, true, true]
// expected A B C D, detected []        -> 0, 0, 4
```

- [x] **Step 2: Write `TestList.swift` and `SequenceMatcher.swift`.**
- [x] **Step 3: Trace the assertions by hand and report.**

---

### Task 10: Test runner and summary

**Files:**
- Create: `Sources/DetectorKit/TestRunner.swift`, `Sources/DetectorKit/TestSummary.swift`
- Test: `Tests/DetectorKitTests/TestRunnerTests.swift`, `Tests/DetectorKitTests/TestSummaryTests.swift`

**Interfaces:**
- Consumes: `TestItem`, `TestList.items`, `SequenceMatcher.match`, `Naming.describe`, `EngineUpdate`, `DetectionEvent`, `TestResult`, `SpeedRunResult`, `HistoryEntry` (Task 11: `mode`, `event`, `slowTotalTimeMs`, `test`).
- Produces:

```swift
public struct SpeedNoteMark: Equatable, Sendable { public var eventID: Int; public var matched: Bool }
public enum TestRunnerOutput: Equatable, Sendable {
    case itemScored(eventID: Int, result: TestResult)
    case speedRunScored(SpeedRunResult, marks: [SpeedNoteMark])
    case finished
}
public final class TestRunner {
    public init(items: [TestItem] = TestList.items, sampleRate: Double, parameters: Parameters)
    public private(set) var currentIndex: Int
    public var currentItem: TestItem? { get }        // nil after the last item
    public var waitingForCountIn: Bool { get }       // true if the current item is a speed run that is not armed
    public func armSpeedRun(atSample: Int)
    public func handle(updates: [EngineUpdate], samplesProcessed: Int) -> [TestRunnerOutput]
    /// Returns the item index whose earlier results are now superseded, or nil.
    public func redo() -> Int?
}

public struct MonoStats: Equatable, Sendable {
    public var count: Int
    public var correctFraction: Double
    public var correctionRate: Double
    public var p95AlgorithmTimeMs: Double
    public var passes: Bool
}
public struct PolyStats: Equatable, Sendable {
    public var count: Int
    public var nameCorrectFraction: Double
    public var notesCorrectFraction: Double
    public var meanTotalTimeMs: Double
}
public struct TestSummary: Equatable, Sendable {
    public var perString: [MonoStats]    // 6 values, test 1
    public var test1: MonoStats
    public var test2: MonoStats
    public var test3: PolyStats
    public var test4: PolyStats
    public static func compute(entries: [HistoryEntry], speedRuns: [SpeedRunResult],
                               items: [TestItem], parameters: Parameters) -> TestSummary
}
```

**Runner rules.**

- **Single and poly items.** The runner tracks the first event that starts after the item became current. It keeps the newest copy of that event from the updates. It scores the item when the event ends, or when `samplesProcessed - onsetSample` reaches `evaluationDelayMs`. Then it moves to the next item.
  - `.single(note)`: `nameCorrect` is `event.fast?.detection.notes == [note]`. `notesCorrect` is nil. `expected` is the note name.
  - `.poly(notes)`: `nameCorrect` is `event.slow?.detection.name == Naming.describe(notes).name`. `notesCorrect` is `event.slow?.detection.notes == notes`. `expected` is the raw line of the notes.
- **Speed run.** The runner ignores every event until `armSpeedRun`. After that, it collects each event in order. When `speedRunEndGapMs` pass with no new onset after at least one event, it matches the fast notes against the expected notes. An event with no fast result adds no note. It emits `.speedRunScored` and moves to the next item.
- **Redo.** `redo()` moves back one item, adds 1 to the redo count of that item, and returns its index. During a speed run that is armed, it restarts the run of the current item. With no earlier item, it returns nil.
- **End.** After the last item, emit `.finished` once.

**Summary rules.**

- Ignore every entry with `test.superseded == true`.
- `test1`: `correctFraction` is the fraction of entries with `nameCorrect`. `correctionRate` is the fraction with `fast.correctionCount > 0`. `p95AlgorithmTimeMs` is the nearest-rank percentile of `fast.algorithmTimeMs`: the value at index `ceil(passPercentile * n) - 1` of the sorted list.
- `test2`: `correctFraction` is the sum of `matched` divided by the sum of `expectedCount` over the speed runs. The other two values come from its entries, as in test 1.
- `passes` is `correctFraction >= passCorrectFraction && correctionRate < passCorrectionRate && p95AlgorithmTimeMs <= passAlgorithmTimeMs`.
- `perString` groups the test 1 entries by the `stringIndex` of their item.
- A group with no entries has 0 in every field and `passes == false`.

- [x] **Step 1: Write the tests.** Build events by hand with a helper `makeEvent(id:onset:fast:slow:)`.
  - A runner with the items `[.single(A2), .poly([A2, E3])]`: a `.started` plus an `.ended` with fast A2 gives `.itemScored` with `nameCorrect == true`, and `currentIndex == 1`.
  - The same first item with fast A3 gives `nameCorrect == false`.
  - An event that never ends is scored when `samplesProcessed` reaches `onsetSample + 28800` at 48000 Hz.
  - The poly item with slow `[A2, E3]` gives `nameCorrect == true` and `notesCorrect == true`. With slow `[A2, E4]` it gives `true` and `false`.
  - A speed run of `[G2, A2, B2]`: events before `armSpeedRun` are ignored. Events G2, A2, B2 after it, then 96000 more samples, give `matched 3, extra 0, missing 0`.
  - `redo()` after the first item returns 0, and `currentIndex == 0`.
  - Summary: 20 test 1 entries, 19 correct, 0 corrections, times 10...29 ms: `correctFraction == 0.95`, `p95AlgorithmTimeMs == 28`, `passes == true`.
  - Summary: the same with one time of 60 ms in place of 29 still passes. Two times of 60 ms do not pass.
- [x] **Step 2: Write `TestRunner.swift` and `TestSummary.swift`.**
- [x] **Step 3: Trace the percentile cases by hand and report.**

---

### Task 11: History, CSV, WAV, and total time

**Files:**
- Create: `Sources/DetectorKit/History.swift`, `CSVExporter.swift`, `WAVFile.swift`, `Timing.swift`
- Test: `Tests/DetectorKitTests/HistoryTests.swift`, `CSVExporterTests.swift`, `WAVFileTests.swift`, `TimingTests.swift`

**Interfaces:**
- Consumes: the Task 1 models.
- Produces:

```swift
public struct HistoryEntry: Equatable, Identifiable, Sendable {
    public let id: Int
    public var mode: EntryMode
    public var event: DetectionEvent
    public var fastTotalTimeMs: Double?
    public var slowTotalTimeMs: Double?
    public var test: TestResult?
}
public struct HistoryStore: Sendable {
    public init(limit: Int)
    public private(set) var entries: [HistoryEntry]   // newest first
    public mutating func append(mode: EntryMode, event: DetectionEvent) -> Int  // returns the entry id
    public mutating func update(id: Int, _ change: (inout HistoryEntry) -> Void)
    public mutating func clear()
}
public enum CSVExporter {
    public static func export(entries: [HistoryEntry], session: SessionInfo,
                              calibration: Calibration, speedRuns: [SpeedRunResult],
                              sampleRate: Double) -> String
}
public enum WAVFile {
    public static func encode(samples: [Float], sampleRate: Int) -> Data   // 32-bit float, mono
    public static func decode(_ data: Data) -> (samples: [Float], sampleRate: Int)?
}
public enum Timing {
    public static func totalTimeMs(onsetSample: Int, anchorSample: Int,
                                   anchorHostSeconds: Double, displayHostSeconds: Double,
                                   sampleRate: Double, inputLatencySeconds: Double) -> Double
}
```

**Rules.**

- **Store.** Entry ids count up from 0 and are never reused. When the count exceeds the limit, the store erases the oldest entry. `update` with an unknown id does nothing.
- **Timing.** The onset host time is `anchorHostSeconds - (anchorSample - onsetSample) / sampleRate`. The result is `(displayHostSeconds - onsetHostTime + inputLatencySeconds) * 1000`.
- **CSV header.** Lines that start with `# `, in this order: `sample_rate`, `buffer_frames`, `input_delay_ms`, `input_name`, `tuning_offset_cents`, `noise_floor_db`, `string_levels_db` (six values with `;` between them). Format: `# key=value`. Then one line per speed run: `# speed_run item=54 bpm=120 expected=15 matched=15 extra=0 missing=0`.
- **CSV columns, in this order.** `entry_id,mode,kind,name,raw_notes,cents,onset_s,fast_note,fast_algorithm_ms,fast_total_ms,fast_corrections,slow_notes,slow_algorithm_ms,slow_total_ms,slow_corrections,hold_ms,corrected,test_number,item_index,expected,name_correct,notes_correct,redo_count,superseded`
- **CSV rows.** Oldest first. `kind`, `name`, `raw_notes`, and `cents` come from `event.displayed`. A nil value is an empty field. Numbers have 2 decimals. Booleans are `true` or `false`. A field with a comma or a quote gets quotes, and a quote inside is doubled.
- **WAV.** A 44-byte header with format code 3 (IEEE float), 1 channel, 32 bits. `decode` returns nil for any other format.

- [x] **Step 1: Write the tests.**

```swift
// Timing: an onset at the anchor, shown 30 ms later, with 10 ms input delay.
XCTAssertEqual(Timing.totalTimeMs(onsetSample: 48000, anchorSample: 48000, anchorHostSeconds: 10.0,
    displayHostSeconds: 10.030, sampleRate: 48000, inputLatencySeconds: 0.010), 40.0, accuracy: 0.001)
// An onset 480 samples before the anchor adds 10 ms.
XCTAssertEqual(Timing.totalTimeMs(onsetSample: 47520, anchorSample: 48000, anchorHostSeconds: 10.0,
    displayHostSeconds: 10.030, sampleRate: 48000, inputLatencySeconds: 0.010), 50.0, accuracy: 0.001)
// Store with limit 3: after 4 appends, entries.count == 3 and entries.map(\.id) == [3, 2, 1].
// WAV: decode(encode([0, 0.5, -0.5], 48000)) returns the same samples and 48000.
// WAV: decode(Data([1, 2, 3])) == nil.
// CSV: the first line is "# sample_rate=48000.00".
// CSV: the first line with no "#" is the column line, exactly as written in the rules.
// CSV: an entry with input name "USB, Audio" writes # input_name="USB, Audio".
// CSV: one free entry for a note A3 has 24 fields, and field 4 is "A".
```

- [x] **Step 2: Write the four source files.**
- [x] **Step 3: Trace the assertions by hand and report.**

---

### Task 12: Audio input

**Files:**
- Create: `App/AudioInput.swift`

**Interfaces:**
- Consumes: `SessionInfo`.
- Produces:

```swift
struct AudioChunk {
    var samples: [Float]
    var firstSampleIndex: Int     // counts from the last start()
    var hostSeconds: Double       // capture time of the first sample, same clock as ProcessInfo.systemUptime
}
final class AudioInput {
    let queue: DispatchQueue                          // serial, .userInteractive
    var onChunk: ((AudioChunk) -> Void)?              // called on `queue`
    var onRestart: ((SessionInfo) -> Void)?           // called on the main queue after a route change or an interruption
    var pendingChunks: Int { get }                    // chunks that wait on `queue`
    func requestPermission(_ completion: @escaping (Bool) -> Void)   // completion on the main queue
    func start() throws -> SessionInfo
    func stop()
}
```

**Decisions.**

- **Session.** Category `.record`, mode `.measurement`. Request a sample rate of 48000 and an IO buffer duration of `256.0 / 48000.0`. Then activate the session.
- **Permission.** Use `AVAudioApplication.requestRecordPermission`.
- **Capture.** Use `AVAudioEngine` with an `AVAudioSinkNode`. Connect `inputNode` to the sink with `inputNode.outputFormat(forBus: 0)`. In the sink block, copy channel 0 into a `[Float]`, convert `timestamp.pointee.mHostTime` to seconds with `mach_timebase_info`, and send the chunk to `queue` with `queue.async`. The array copy on the audio thread is a known compromise for a probe.
- **Session info.** `sampleRate` is `session.sampleRate`. `bufferFrames` is `Int((session.ioBufferDuration * session.sampleRate).rounded())`. `inputDelayMs` is `session.inputLatency * 1000`. `inputName` is `session.currentRoute.inputs.first?.portName ?? "unknown"`.
- **Restart.** Observe `AVAudioSession.routeChangeNotification` and `AVAudioSession.interruptionNotification`. On a route change, and when an interruption ends, stop, start again, reset the sample index to 0, and call `onRestart`.
- `pendingChunks` uses a counter with a lock.

- [x] **Step 1: Write `AudioInput.swift`.** This file has no unit test. Gate B compiles it, and Gate C tests it on the device.
- [x] **Step 2: Read every AVFoundation call again and state in the report any call whose exact signature is uncertain.** The orchestrator lists those calls for the Gate B log check.

---

### Task 13: App model

**Files:**
- Create: `App/AppModel.swift`

**Interfaces:**
- Consumes: `AudioInput`, `AudioChunk`, `DetectionEngine`, `CalibrationSession`, `TestRunner`, `TestSummary.compute`, `HistoryStore`, `CSVExporter.export`, `WAVFile.encode`, `Timing.totalTimeMs`, and the Task 1 models.
- Produces:

```swift
@MainActor final class AppModel: ObservableObject {
    enum Phase: Equatable { case needsPermission, permissionDenied, calibrating, running }
    enum Mode: Equatable { case free, test }
    @Published private(set) var phase: Phase
    @Published private(set) var mode: Mode
    @Published private(set) var calibrationStringIndex: Int?      // nil during the silence
    @Published private(set) var hasStoredCalibration: Bool
    @Published private(set) var displayed: Detection?             // nil shows the dash
    @Published private(set) var displayedAlgorithmMs: Double?
    @Published private(set) var displayedTotalMs: Double?
    @Published private(set) var entries: [HistoryEntry]           // newest first
    @Published private(set) var session: SessionInfo?
    @Published private(set) var pendingChunks: Int
    @Published private(set) var currentTestItem: TestItem?
    @Published private(set) var countInBeat: Int?                 // 1...4 during a count-in
    @Published private(set) var summary: TestSummary?             // not nil when test mode ends
    @Published private(set) var isRecordingWAV: Bool
    func onAppear()
    func skipCalibration()
    func recalibrate()
    func setMode(_ mode: Mode)
    func redoTestItem()
    func startCountIn()            // for the current speed run item
    func clearHistory()
    func exportCSV() -> URL?       // a file in the temporary directory
    func toggleWAVRecording()      // on stop, writes Documents/probe-<unix time>.wav
}
```

**Decisions.**

- **Threads.** The engine, the calibration session, and the test runner live on `audioInput.queue`. Each result goes to the main queue with `DispatchQueue.main.async`.
- **Total time.** The model keeps the `firstSampleIndex` and `hostSeconds` of the newest chunk as the anchor. On the main queue, when a path of an event first appears, it calls `Timing.totalTimeMs` with `ProcessInfo.processInfo.systemUptime` as the display time. It stores the result in `fastTotalTimeMs` or `slowTotalTimeMs` of the entry.
- **Displayed times.** They are the times of `event.displayedPath`.
- **History.** `.started` appends an entry. `.updated` and `.ended` update it. The model keeps a map from event id to entry id. `.ended` sets `displayed` to nil if no newer event is active.
- **Calibration.** Each `.stringCaptured` appends a `.calibration` entry. The event of that entry has a fast path built with `Naming.describe([detected], centsOffset:)`. `.finished` saves the calibration as JSON in `UserDefaults` under the key `calibration`, creates the engine, and sets the phase to `.running`.
- **Skip.** `skipCalibration` loads the stored calibration and creates the engine.
- **Restart.** `onRestart` creates a new engine with the same calibration and the new sample rate, and clears the event map.
- **Test mode.** `setMode(.test)` creates a `TestRunner` and clears `summary`. `.itemScored` sets `test` on the entry. `redoTestItem` sets `superseded` on the entries of the returned item index. `.finished` computes the summary.
- **Count-in.** `startCountIn` shows the beats 1 to 4 at the tempo of the item with a timer. After beat 4, it calls `armSpeedRun(atSample: engine.samplesProcessed)` on the queue.
- **Screen.** `onAppear` sets `UIApplication.shared.isIdleTimerDisabled = true` and requests the permission.
- **WAV.** The recording keeps at most 5 minutes of samples.
- `pendingChunks` updates once per chunk.

- [x] **Step 1: Write `AppModel.swift`.**
- [x] **Step 2: List in the report every `DetectorKit` symbol that the file uses, with the task that produces it.** The reviewer compares this list with the Interfaces blocks.

---

### Task 14: Views

**Files:**
- Modify: `App/ProbeApp.swift` (replace the placeholder)
- Create: `App/Views/RootView.swift`, `CalibrationView.swift`, `DetectionView.swift`, `HistoryBarView.swift`, `TopBarView.swift`, `SummaryView.swift`

**Interfaces:**
- Consumes: every published property and method of `AppModel` (Task 13), `Detection.rawLine`, `HistoryEntry`, `TestItem`, `TestSummary`, `MonoStats`, `PolyStats`, `Parameters`.
- Produces: `struct RootView: View`. `ProbeApp` creates one `@StateObject` `AppModel` and shows `RootView` with it as an environment object.

**Layout.** The background is black everywhere. The text is white.

- **`RootView`.** It switches on `phase`.
  - `.needsPermission`: an empty black screen.
  - `.permissionDenied`: the text "The app needs the microphone. Turn it on in Settings."
  - `.calibrating`: `CalibrationView`.
  - `.running`: `TopBarView` at the top edge. Under it, an `HStack` with `DetectionView` at 70% of the width and `HistoryBarView` at 30%. The debug line is at the bottom edge. If `summary` is not nil, `SummaryView` shows as a sheet.
- **`CalibrationView`.** With `calibrationStringIndex == nil`: "Stay silent". Otherwise: "Play the open <name> string", plus "String N of 6". A "Skip" button shows if `hasStoredCalibration` is true.
- **`DetectionView`.**
  - In test mode, the prompt of `currentTestItem` is above the center. For a speed run that waits, a "Start count-in" button shows. During a count-in, the beat number shows.
  - Center: `displayed?.name`, or `—`, at 96 points.
  - Under it: `displayed?.rawLine` at 28 points.
  - Under that, at 16 points: `"algorithm 23 ms · total 41 ms · +4 cents"`. The cents part shows only if `centsOffset` is not nil.
- **`HistoryBarView`.** A `List` of `entries`. Each row shows the kind, the name, the raw line, and `"23 / 41 ms"`. A corrected entry shows `↻`. A test entry is green if `nameCorrect` is true, and red otherwise. A superseded entry is gray.
- **`TopBarView`.** Small buttons: a mode picker with "Free" and "Test", "Recalibrate", "Clear", "Export CSV", "Redo" (test mode only), and "Rec" for the WAV switch. "Export CSV" calls `exportCSV()` and shows the URL in a share sheet.
- **Debug line.** `"48000 Hz · 256 frames · 8.2 ms input delay · iPhone Microphone · queue 0"` at 12 points.
- **`SummaryView`.** One row per string and one row per test. A mono row shows the correct percentage, the correction rate, the 95th percentile algorithm time, and "PASS" or "FAIL". Next to each value, it shows the pass value from `Parameters`. A poly row shows the two percentages and the mean total time, with no pass mark.

- [x] **Step 1: Write the seven files.**
- [x] **Step 2: List in the report every `AppModel` member that the views use.** The reviewer compares this list with Task 13's Interfaces block.

---

## Gate C: Device Checklist

The owner does this checklist on the iPhone after Gate B passes. The app runs in the Release configuration.

- [ ] The app asks for the microphone. After "Allow", the calibration screen appears.
- [ ] After "Don't Allow" on a fresh install, the app shows the Settings message and does not crash.
- [ ] The six-string step advances on each string and ends on the detection screen.
- [ ] The debug line shows a buffer of 256 frames or the real size, and the queue number stays near 0. If the queue number grows, set `slowHopInterval` to 2 and build again.
- [ ] A single note shows its name. A dash returns after the note fades.
- [ ] Two notes together show an interval. An open E chord shows `E major`.
- [ ] The history bar gets one entry per event, with two times.
- [ ] Plug in an audio interface or headphones with a mic during use. The debug line changes and detection continues.
- [ ] Receive a phone call or start Siri, then return. Detection continues.
- [ ] Test mode runs all 79 items. The summary screen appears.
- [ ] "Export CSV" produces a file that opens on the Mac.
- [ ] "Rec" produces a WAV file that is visible in the Files app.
- [ ] Do the full test list on the three signals from the spec. Export one CSV file per signal and commit the files to `build-logs/`.

## After Gate C

The pass values in the spec decide the result. The orchestrator reads the CSV files and writes the measured values next to the pass values for the owner. The deferred grilling session on the design doc starts from those numbers.
