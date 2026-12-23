# Plan 3: PracticeStore Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking. The Orchestrator Instructions of `2026-11-30-slice-1-detection-probe.md` replace every "run the test" step of that skill, because this machine has no Swift compiler.

**Goal:** Build the package that keeps the player data: the records of each run, the schedule and the streak of each routine, the trend numbers, the statistics for the weighted selector, and one history file.

**Architecture:** `PracticeStore` holds plain `Codable` records and pure functions over them. One class, `HistoryStore`, reads and writes one JSON file at a URL that the host gives. The package does not know `PracticeEngine`. The app converts the events of the runner to records in Plan 4.

**Tech Stack:** Swift 5.9 in Swift 5 language mode, XCTest, Swift Package Manager, Foundation `JSONEncoder`, iOS 17, macOS 13.

**Spec:** `docs/superpowers/specs/2026-12-22-motif-architecture-design.md` (the "design"). It adds to `docs/superpowers/specs/2026-11-19-music-trainer-design.md` (the "main spec"). Read the design sections "Selectors", "Library, slots, and versions", "Scoring", and "Packages" before any task. Read the main spec sections "Streak, pause, and schedule" and "History".

## Plan Series

| Plan | Packages | State |
|---|---|---|
| 1 | `MusicCore`, `PracticeModel` | Complete. |
| 2 | `PracticeEngine` | Complete. The final build passed on 2026-12-22. |
| 3 (this plan) | `PracticeStore`, one field in `PracticeEngine` | |
| 4 | `App` | Not written |
| 5 (later slice) | `App`: `YouTubeSource` | |

## Global Constraints

- No Swift toolchain exists on this machine. Do not install one. Do not try to compile or run Swift here.
- `PracticeStore` imports only `Foundation` and `PracticeModel`. Its tests import only `XCTest` and those two modules.
- `PracticeStore` depends on `PracticeModel`. It does not depend on `PracticeEngine` or on `DetectorKit`. `PracticeEngine` does not depend on `PracticeStore`.
- Minimum version: iOS 17 and macOS 13. Swift 5 language mode in every target. Do not use Swift 6 strict concurrency features.
- Every public struct has an explicit `public init` that takes all stored properties in declaration order.
- Every record type uses the synthesized `Codable` code. No task writes `init(from:)` or `encode(to:)` by hand.
- No file calls `Date()`. The host passes each date and each `LocalDay`.
- Only `HistoryStore.swift` uses `FileManager` or writes a file.
- The app stores no audio of an attempt. No record holds audio data or a path to a take.
- The name `Measurement` of `PracticeModel` also exists in `Foundation`. Write `PracticeModel.Measurement` in every file of this plan.
- Every number that the design or the main spec names is a static constant of `StoreDefaults`. No task hardcodes such a number in logic.
- An implementer changes only the files in its task. An implementer does not commit.
- Shell scripts use LF line endings.

## Decisions Made in This Plan

The design left these points open. The plan decides them. The owner can change them.

- **Owner decision, 2026-12-22: skip reason.** `SkipEvent` gets a `reason` field with the cases `missingMedia` and `emptyPool`. The stored skip keeps it.
- **Owner decision, 2026-12-22: unit tag.** An `AttemptRecord` stores `value`, `base`, and a `unit` tag: `tempo`, `speed`, or `timeout`. The app fills the tag from the motif. The record does not store a `TimeBase`.
- **Persistence method.** One JSON file holds all runs and all schedules. Every change writes the whole file with an atomic write. SwiftData is not used, because a reviewer cannot trace its macros by hand. Cost if wrong: a history of many megabytes writes slowly, and a later plan splits the file per routine.
- **Format version.** The file has `formatVersion` 1. A store refuses a file with a higher number. A later change to a record field needs version 2 and a conversion step.
- **Records copy the engine types.** `RecordedPass` and `RecordedSkipReason` have the same raw values as `PassKind` and `SkipReason` of `PracticeEngine`. The app converts by raw value.
- **The engine decides streak eligibility.** A `RunRecord` stores `streakEligible` from the `RunSummary`. The store does not compute it again.
- **Streak scope.** The streak is per routine, as the main spec decision says. No global streak exists.
- **Streak and today.** A due day that is today and has no eligible run does not break the streak. The day is not over.
- **Streak and schedule edits.** The store computes the streak from all runs with the current schedule. A schedule edit can change the streak number.
- **A quit run is stored.** Its finished attempts feed the trends and the statistics. It never extends the streak.
- **Lap records carry the motif.** `LapRecord` has the fields of `LapEvent` plus `motifID`.
- **Highest clean value in a trend.** The trend reads it from the attempts: the highest `value` with a `pass` verdict. This includes a late self-grade verdict, which a `LapRecord` does not.
- **Timing deviation.** The trend point of a run is the population standard deviation of all timing errors of the motif in that run.
- **Erase and shared motifs.** A motif has one history across all routines. "Erase the history of one routine" erases the runs of that routine, with the attempts of its motifs in those runs.
- **Erase and schedules.** A schedule is not history. No erase command changes a schedule.
- **Class name, changed after the final review.** The class of Task 7 is `PracticeHistoryStore` in the code. This plan calls it `HistoryStore`. `DetectorKit` has a public `HistoryStore`, and the app imports both packages. The file names did not change.
- **Out of scope: recomputed scores.** The record keeps the raw measurements, the kind of the evaluator, and its settings. The recompute step needs the evaluators of `PracticeEngine`, so Plan 4 owns it.
- **Out of scope: resume after an app kill.** The 30-minute rule needs the saved state of the runner. Plan 4 owns it.

## Review Focus

Each line names an input that the specs do not mention. The owning task has a test for it.

1. **A history file with bytes that are not valid JSON.** The store must throw. It must not change the file. Test in Task 7.
2. **A score or a measurement that is NaN or infinite.** The save must succeed, and the load must give the same value. A trend must skip the value. Tests in Task 7 and Task 6.
3. **The device clock moves back, so a run has a day after today.** The streak must ignore that day and must end. Test in Task 4.
4. **The app saves one run twice.** The store must keep one copy. Test in Task 7.
5. **A schedule with no weekday.** `Schedule.init` must replace it with every day. A decoded schedule with no weekday must give a streak of 0 and must not loop. Tests in Task 2 and Task 4.

---

## Orchestrator Instructions

The Orchestrator Instructions of `2026-11-30-slice-1-detection-probe.md` apply, with the points that Plan 1 and Plan 2 replaced. These points replace the matching points there.

- **Branch.** Continue on `practice-model`.
- **Commit message.** `feat(store): task N <name>`. Task 1 uses `feat(engine): task 1 skip reason`.
- **Models.** Every implementer and every reviewer: `sonnet`.
- **The owner moves code by copy and paste.** At each gate, list the changed files for the owner.

| Wave | Tasks | Then |
|---|---|---|
| 1 | 1, 2 | |
| 2 | 3, 4 | **Gate 0** |
| 3 | 5, 6, 7 | **Gate A** |

- **Gate 0.** Pass: `engine-test.log` and `store-test.log` show that every test passes.
- **Gate A.** Pass: every test of `MusicCore`, `PracticeModel`, `PracticeEngine`, and `PracticeStore` passes.

Every task uses the same five steps.

- [ ] Step 1: Write the tests of the task.
- [ ] Step 2: Write the code to the signatures of the task.
- [ ] Step 3: Trace each assertion by hand against the code. Report each assertion that you cannot confirm.
- [ ] Step 4: Static review by a fresh reviewer.
- [ ] Step 5: The orchestrator commits the files of the task.

---

## File Structure

```
build.sh                                   add one test run (Task 2)
Packages/PracticeEngine/                   SkipReason (Task 1)
Packages/PracticeStore/
  Package.swift
  Sources/PracticeStore/
    LocalDay.swift                         LocalDay, Schedule, StoreDefaults
    Records.swift                          ValueUnit, RecordedPass, RecordedSkipReason, RunOutcome,
                                           AttemptRecord, LapRecord, SkipRecord, RunRecord
    Streak.swift                           Streak
    HistoryItemStats.swift                 HistoryItemStats
    Trend.swift                            TrendMetric, TrendPoint, LabelAccuracy, Trend
    HistoryStore.swift                     RoutineSchedule, HistoryFile, StoreError, HistoryStore
  Tests/PracticeStoreTests/                one test file per source file, plus StoreTestSupport.swift
```

---

### Task 1: Skip reason in the engine

**Files:**
- Modify: `Packages/PracticeEngine/Sources/PracticeEngine/RunTypes.swift` (`SkipEvent`, near line 98)
- Modify: `Packages/PracticeEngine/Sources/PracticeEngine/RoutineRunner.swift` (`recordSkip` and `skipForMissingMedia`, near lines 435 to 452)
- Test: `Packages/PracticeEngine/Tests/PracticeEngineTests/RunnerPlanTests.swift`

**Interfaces — Produces:**

```swift
// RunTypes.swift
public enum SkipReason: String, Codable, Sendable { case missingMedia, emptyPool }

public struct SkipEvent: Equatable, Sendable {
    public let slotIndex: Int
    public let routineLap: Int
    public let motifID: UUID
    public let reason: SkipReason
    public init(slotIndex: Int, routineLap: Int, motifID: UUID, reason: SkipReason)
}
```

- [ ] **Step 1: Add one assertion to each of two tests that exist.**

```swift
// in testMissingMediaSkipsTheMotif, after the assertion on skips[0].slotIndex
XCTAssertEqual(r.skips[0].reason, .missingMedia)
// in testAnEmptyPoolSkipsTheMotif, at the end
XCTAssertEqual(r.skips.first?.reason, .emptyPool)
```

- [ ] **Step 2: Add `SkipReason` and the `reason` field. Change `recordSkip()` to `recordSkip(reason: SkipReason)`.** `skipForMissingMedia` passes `.emptyPool` for an empty item list and `.missingMedia` for a clip with no media. An empty pool is tested first, as today. `SkipEvent(` has one call site in the sources and none in the tests.
- [ ] **Step 3: Trace both assertions by hand.**
- [ ] **Step 4: Static review.**
- [ ] **Step 5: Commit.** `git add` the three files by path. Message: `feat(engine): task 1 skip reason`.

---

### Task 2: Scaffold, `LocalDay`, and `Schedule`

**Files:**
- Create: `Packages/PracticeStore/Package.swift`
- Create: `Packages/PracticeStore/Sources/PracticeStore/LocalDay.swift`
- Create: `Packages/PracticeStore/Tests/PracticeStoreTests/LocalDayTests.swift`
- Modify: `build.sh`

**Interfaces — Produces:**

```swift
public enum StoreDefaults {
    public static let statsWindow: Int = 20          // design: "its last 20 attempts"
    public static let formatVersion: Int = 1
}

public struct LocalDay: Hashable, Comparable, Codable, Sendable {
    public let year: Int
    public let month: Int                            // 1...12
    public let day: Int                              // 1...31
    public init(year: Int, month: Int, day: Int)
    public init(date: Date, calendar: Calendar)      // the year, month, and day components of the date
    public init(dayNumber: Int)
    public var dayNumber: Int { get }                // days from 1970-01-01. That day is 0.
    public var weekday: Int { get }                  // 1 = Sunday ... 7 = Saturday, as Calendar gives it
    public func adding(days: Int) -> LocalDay
    public static func < (a: LocalDay, b: LocalDay) -> Bool    // compares dayNumber
}

public struct Schedule: Equatable, Codable, Sendable {
    public let weekdays: Set<Int>                    // 1 = Sunday ... 7 = Saturday
    public init(weekdays: Set<Int>)                  // keeps 1...7 only. An empty result becomes every day.
    public static let everyDay: Schedule
    public func isDue(_ day: LocalDay) -> Bool
}
```

`Package.swift` copies `Packages/PracticeEngine/Package.swift` with these changes: the name is `PracticeStore`, the one dependency is `.package(path: "../PracticeModel")`, the target depends on `"PracticeModel"`, and the test target `PracticeStoreTests` depends on `"PracticeStore"` and `"PracticeModel"`.

`build.sh` gets one test run after the engine run, in the same form. The log is `build-logs/store-test.log` and the exit line is `store tests exit: $?`. Add `build-logs/store-test.log` to the `tail` line after `engine-test.log`.

- [ ] **Step 1: Write `LocalDayTests.swift`.**

```swift
func testDayNumberAndWeekday() {
    XCTAssertEqual(LocalDay(year: 1970, month: 1, day: 1).dayNumber, 0)
    XCTAssertEqual(LocalDay(year: 1970, month: 1, day: 1).weekday, 5)          // Thursday
    XCTAssertEqual(LocalDay(year: 2026, month: 12, day: 22).dayNumber, 20809)
    XCTAssertEqual(LocalDay(year: 2026, month: 12, day: 22).weekday, 3)        // Tuesday
    XCTAssertEqual(LocalDay(dayNumber: -1), LocalDay(year: 1969, month: 12, day: 31))
    XCTAssertEqual(LocalDay(dayNumber: -1).weekday, 4)                         // Wednesday
    XCTAssertEqual(LocalDay(dayNumber: 20809), LocalDay(year: 2026, month: 12, day: 22))
}
func testAddingCrossesMonthAndYear() {
    XCTAssertEqual(LocalDay(year: 2024, month: 2, day: 28).adding(days: 1), LocalDay(year: 2024, month: 2, day: 29))
    XCTAssertEqual(LocalDay(year: 2024, month: 2, day: 29).adding(days: 1), LocalDay(year: 2024, month: 3, day: 1))
    XCTAssertEqual(LocalDay(year: 2026, month: 12, day: 31).adding(days: 1), LocalDay(year: 2027, month: 1, day: 1))
    XCTAssertEqual(LocalDay(year: 2026, month: 1, day: 1).adding(days: -1), LocalDay(year: 2025, month: 12, day: 31))
}
func testOrder() {
    XCTAssertLessThan(LocalDay(year: 2025, month: 12, day: 31), LocalDay(year: 2026, month: 1, day: 1))
}
func testTheDayOfADateDependsOnTheTimeZone() {
    var utc = Calendar(identifier: .gregorian); utc.timeZone = TimeZone(secondsFromGMT: 0)!
    var plusOne = Calendar(identifier: .gregorian); plusOne.timeZone = TimeZone(secondsFromGMT: 3600)!
    let date = Date(timeIntervalSince1970: 86399)
    XCTAssertEqual(LocalDay(date: date, calendar: utc), LocalDay(year: 1970, month: 1, day: 1))
    XCTAssertEqual(LocalDay(date: date, calendar: plusOne), LocalDay(year: 1970, month: 1, day: 2))
}
func testSchedule() {
    XCTAssertEqual(Schedule.everyDay.weekdays, [1, 2, 3, 4, 5, 6, 7])
    XCTAssertEqual(Schedule(weekdays: []), .everyDay)                          // Review Focus 5
    XCTAssertEqual(Schedule(weekdays: [0, 8]), .everyDay)
    XCTAssertEqual(Schedule(weekdays: [2, 9]).weekdays, [2])
    let tuesday = LocalDay(year: 2026, month: 12, day: 22)
    XCTAssertTrue(Schedule(weekdays: [3]).isDue(tuesday))
    XCTAssertFalse(Schedule(weekdays: [2, 4, 6]).isDue(tuesday))
}
```

- [ ] **Step 2: Write `Package.swift`, `LocalDay.swift`, and the `build.sh` change.** The day number uses integer arithmetic only, with these two functions. Swift integer division truncates toward zero, and the code depends on that.

```swift
// days from 1970-01-01 for a civil date
static func days(year: Int, month: Int, day: Int) -> Int {
    let y = month <= 2 ? year - 1 : year
    let era = (y >= 0 ? y : y - 399) / 400
    let yoe = y - era * 400
    let doy = (153 * (month > 2 ? month - 3 : month + 9) + 2) / 5 + day - 1
    let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
    return era * 146097 + doe - 719468
}
// the civil date for a day number
static func civil(_ dayNumber: Int) -> (year: Int, month: Int, day: Int) {
    let z = dayNumber + 719468
    let era = (z >= 0 ? z : z - 146096) / 146097
    let doe = z - era * 146097
    let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365
    let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
    let mp = (5 * doy + 2) / 153
    let day = doy - (153 * mp + 2) / 5 + 1
    let month = mp < 10 ? mp + 3 : mp - 9
    return (yoe + era * 400 + (month <= 2 ? 1 : 0), month, day)
}
// weekday
((dayNumber % 7) + 7 + 4) % 7 + 1
```

- [ ] **Step 3: Trace each assertion by hand.** Do the arithmetic of `days` for 1970-01-01 and 2026-12-22, and of `civil` for -1 and 20809.
- [ ] **Step 4: Static review.**
- [ ] **Step 5: Commit.** Message: `feat(store): task 2 scaffold, local day, schedule`.

---

### Task 3: Records

**Files:**
- Create: `Packages/PracticeStore/Sources/PracticeStore/Records.swift`
- Create: `Packages/PracticeStore/Tests/PracticeStoreTests/StoreTestSupport.swift`
- Create: `Packages/PracticeStore/Tests/PracticeStoreTests/RecordsTests.swift`

**Interfaces — Consumes:** `LocalDay` (Task 2). `AttemptResult`, `Verdict`, `PracticeModel.Measurement`, `Settings` (`PracticeModel`).

**Interfaces — Produces:**

```swift
public enum ValueUnit: String, Codable, Sendable { case tempo, speed, timeout }
public enum RecordedPass: String, Codable, Sendable { case normal, audible, silent }
public enum RecordedSkipReason: String, Codable, Sendable { case missingMedia, emptyPool }
public enum RunOutcome: String, Codable, Sendable { case finished, quit }

public struct AttemptRecord: Equatable, Codable, Sendable {
    public let slotIndex: Int
    public let motifID: UUID
    public let contentVersion: Int
    public let routineLap: Int
    public let motifLap: Int
    public let itemID: String
    public let label: String?              // the answer label of the intended target, for a tap quiz
    public let value: Double
    public let base: Double
    public let unit: ValueUnit
    public let pass: RecordedPass
    public let isExtra: Bool
    public let counted: Bool               // the attempt counts for the streak
    public let micClosedByRule: Bool
    public let seconds: Double             // the prompt time plus the listening time of the plan
    public let gapDriftBpm: Double?
    public let evaluatorKind: String       // the kind of the PartBox of the evaluator
    public let scoreSettings: Settings     // the settings of the evaluator at the time of the attempt
    public let result: AttemptResult
}

public struct LapRecord: Equatable, Codable, Sendable {
    public let slotIndex: Int
    public let motifID: UUID
    public let routineLap: Int
    public let motifLap: Int
    public let attempts: Int
    public let highestClean: Double?
    public let succeeded: Bool
    public let isExtra: Bool
}

public struct SkipRecord: Equatable, Codable, Sendable {
    public let slotIndex: Int
    public let routineLap: Int
    public let motifID: UUID
    public let reason: RecordedSkipReason
}

public struct RunRecord: Identifiable, Equatable, Codable, Sendable {
    public let id: UUID
    public let routineID: UUID
    public let day: LocalDay               // the local calendar day at the start of the run
    public let startedAt: Date
    public let outcome: RunOutcome
    public let wasPaused: Bool
    public let streakEligible: Bool
    public let score: Double?              // nil for a run that paused or did not finish
    public let slotScores: [Double?]
    public let attempts: [AttemptRecord]
    public let laps: [LapRecord]
    public let skips: [SkipRecord]
}
```

Each struct has a `public init` with all stored properties in declaration order.

`StoreTestSupport.swift` produces the helpers that Tasks 5, 6, and 7 use:

```swift
enum Make {
    static let motif = UUID(uuidString: "00000000-0000-0000-0000-0000000000A1")!
    static let otherMotif = UUID(uuidString: "00000000-0000-0000-0000-0000000000A2")!
    static let routine = UUID(uuidString: "00000000-0000-0000-0000-0000000000B1")!
    static let otherRoutine = UUID(uuidString: "00000000-0000-0000-0000-0000000000B2")!
    static func day(_ d: Int) -> LocalDay                 // LocalDay(year: 2026, month: 12, day: d)
    static func timing(_ ms: Double) -> PracticeModel.Measurement
        // targetIndex 0, correct true, centsError 0, timingErrorMs ms, responseTimeMs nil
    static func attempt(item: String = "i0", verdict: Verdict? = nil, score: Double? = nil, value: Double = 100,
                        version: Int = 1, motif: UUID = Make.motif, label: String? = nil,
                        measurements: [PracticeModel.Measurement] = [], gapDrift: Double? = nil,
                        seconds: Double = 2, isExtra: Bool = false) -> AttemptRecord
        // slotIndex 0, routineLap 1, motifLap 1, base 100, unit .tempo, pass .normal, counted true,
        // micClosedByRule false, evaluatorKind "detector", scoreSettings .empty
    static func run(day: LocalDay, order: Int = 0, routine: UUID = Make.routine, eligible: Bool = true,
                    id: UUID = UUID(), score: Double? = nil, attempts: [AttemptRecord] = []) -> RunRecord
        // startedAt = Date(timeIntervalSince1970: Double(day.dayNumber * 86400 + order))
        // outcome .finished, wasPaused false, slotScores [], laps [], skips []
}
```

- [ ] **Step 1: Write `StoreTestSupport.swift` and `RecordsTests.swift`.**

```swift
func testARunSurvivesJSON() throws {
    let attempt = Make.attempt(verdict: .pass, score: 87.5, label: "maj7",
                               measurements: [Make.timing(-12)], gapDrift: 1.5)
    let lap = LapRecord(slotIndex: 0, motifID: Make.motif, routineLap: 1, motifLap: 1, attempts: 1,
                        highestClean: 100, succeeded: true, isExtra: false)
    let skip = SkipRecord(slotIndex: 1, routineLap: 1, motifID: Make.otherMotif, reason: .missingMedia)
    let run = RunRecord(id: UUID(), routineID: Make.routine, day: Make.day(22),
                        startedAt: Date(timeIntervalSince1970: 1_797_900_000.25), outcome: .finished,
                        wasPaused: true, streakEligible: true, score: nil, slotScores: [87.5, nil],
                        attempts: [attempt], laps: [lap], skips: [skip])
    let data = try JSONEncoder().encode(run)
    XCTAssertEqual(try JSONDecoder().decode(RunRecord.self, from: data), run)
}
func testRawValuesMatchTheEngine() {
    XCTAssertEqual(RecordedPass.allRaw, ["normal", "audible", "silent"])
    XCTAssertEqual(RecordedSkipReason.missingMedia.rawValue, "missingMedia")
    XCTAssertEqual(RecordedSkipReason.emptyPool.rawValue, "emptyPool")
    XCTAssertEqual(ValueUnit(rawValue: "timeout"), .timeout)
    XCTAssertEqual(RunOutcome(rawValue: "quit"), .quit)
}
```

`allRaw` is a test helper in `RecordsTests.swift`:

```swift
private extension RecordedPass {
    static var allRaw: [String] { [RecordedPass.normal, .audible, .silent].map(\.rawValue) }
}
```

- [ ] **Step 2: Write `Records.swift`.**
- [ ] **Step 3: Trace each assertion by hand.** Make sure that `[Double?]` with a `nil` element decodes to the same list.
- [ ] **Step 4: Static review.**
- [ ] **Step 5: Commit.** Message: `feat(store): task 3 records`.

---

### Task 4: Streak

**Files:**
- Create: `Packages/PracticeStore/Sources/PracticeStore/Streak.swift`
- Create: `Packages/PracticeStore/Tests/PracticeStoreTests/StreakTests.swift`

**Interfaces — Consumes:** `LocalDay`, `Schedule` (Task 2).

**Interfaces — Produces:**

```swift
public enum Streak {
    /// The number of due days in a row, back from `today`, that have a completed run.
    public static func count(completedDays: Set<LocalDay>, schedule: Schedule, today: LocalDay) -> Int
}
```

The rules, from the main spec and the decisions of this plan:

1. The walk starts at `today` and moves back one day at a time. It ends after the earliest completed day.
2. A day that is not due is passed over. It does not count, also if it has a completed run.
3. A due day with a completed run adds 1.
4. A due day with no completed run ends the walk. The one exception is `today`, which is passed over.
5. A completed day after `today` is never visited.

This test file does not use `Make`, because Task 3 is in the same wave. It has its own helper: `private func d(_ day: Int) -> LocalDay { LocalDay(year: 2026, month: 12, day: day) }`. In December 2026, day 18 is a Friday, day 21 is a Monday, day 22 is a Tuesday, and day 23 is a Wednesday.

- [ ] **Step 1: Write `StreakTests.swift`.**

```swift
let mwf = Schedule(weekdays: [2, 4, 6])

func testDaysInARow() {
    XCTAssertEqual(Streak.count(completedDays: [d(20), d(21), d(22)], schedule: .everyDay, today: d(22)), 3)
}
func testTodayWithNoRunDoesNotBreak() {
    XCTAssertEqual(Streak.count(completedDays: [d(20), d(21)], schedule: .everyDay, today: d(22)), 2)
}
func testAMissedDueDayBreaks() {
    XCTAssertEqual(Streak.count(completedDays: [d(19), d(21)], schedule: .everyDay, today: d(21)), 1)
    XCTAssertEqual(Streak.count(completedDays: [d(19)], schedule: .everyDay, today: d(21)), 0)
}
func testADayThatIsNotDueDoesNotBreakAndDoesNotExtend() {
    XCTAssertEqual(Streak.count(completedDays: [d(18), d(21)], schedule: mwf, today: d(22)), 2)
    XCTAssertEqual(Streak.count(completedDays: [d(22)], schedule: mwf, today: d(22)), 0)
    XCTAssertEqual(Streak.count(completedDays: [d(18), d(22), d(23)], schedule: mwf, today: d(23)), 1)
}
func testNoRuns() {
    XCTAssertEqual(Streak.count(completedDays: [], schedule: .everyDay, today: d(22)), 0)
}
func testARunAfterTodayIsIgnored() {                                           // Review Focus 3
    XCTAssertEqual(Streak.count(completedDays: [d(25)], schedule: .everyDay, today: d(22)), 0)
    XCTAssertEqual(Streak.count(completedDays: [d(21), d(25)], schedule: .everyDay, today: d(22)), 1)
}
func testADecodedScheduleWithNoWeekdayGivesZero() throws {                     // Review Focus 5
    let empty = try JSONDecoder().decode(Schedule.self, from: Data(#"{"weekdays":[]}"#.utf8))
    XCTAssertEqual(Streak.count(completedDays: [d(21), d(22)], schedule: empty, today: d(22)), 0)
}
```

- [ ] **Step 2: Write `Streak.swift`.** The loop variable is a day number that decreases from `today.dayNumber` to the lowest day number of `completedDays`. No other loop exists.
- [ ] **Step 3: Trace each assertion by hand.**
- [ ] **Step 4: Static review.**
- [ ] **Step 5: Commit.** Message: `feat(store): task 4 streak`.

---

### Task 5: Statistics for the weighted selector

**Files:**
- Create: `Packages/PracticeStore/Sources/PracticeStore/HistoryItemStats.swift`
- Create: `Packages/PracticeStore/Tests/PracticeStoreTests/HistoryItemStatsTests.swift`

**Interfaces — Consumes:** `RunRecord`, `AttemptRecord` (Task 3). `StoreDefaults.statsWindow` (Task 2). `Make` (Task 3). `ItemStats` of `PracticeModel`: `func recentVerdicts(itemID: String) -> [Verdict]`, oldest first.

**Interfaces — Produces:**

```swift
public struct HistoryItemStats: ItemStats {
    public init(runs: [RunRecord], motifID: UUID, contentVersion: Int, window: Int = StoreDefaults.statsWindow)
    public func recentVerdicts(itemID: String) -> [Verdict]
}
```

The rules:

- The runs are read in the order of `startedAt`, whatever the order of the list. The attempts of one run keep their order.
- An attempt is used only if its `motifID` and its `contentVersion` match and its verdict is not `nil`.
- The result holds the last `window` verdicts of the item, oldest first. A `window` of 0 or less gives an empty list.
- The runs of every routine are used, because a motif has one history across all routines.

- [ ] **Step 1: Write the tests.**

```swift
func testVerdictsAcrossRunsOldestFirst() {
    let late = Make.run(day: Make.day(22), attempts: [Make.attempt(verdict: .fail), Make.attempt(verdict: .pass)])
    let early = Make.run(day: Make.day(21), routine: Make.otherRoutine, attempts: [Make.attempt(verdict: .pass)])
    let stats = HistoryItemStats(runs: [late, early], motifID: Make.motif, contentVersion: 1)
    XCTAssertEqual(stats.recentVerdicts(itemID: "i0"), [.pass, .fail, .pass])
    XCTAssertEqual(stats.recentVerdicts(itemID: "unknown"), [])
}
func testFilters() {
    let run = Make.run(day: Make.day(22), attempts: [
        Make.attempt(verdict: .pass, version: 2),
        Make.attempt(verdict: .fail, version: 1),              // old content version
        Make.attempt(verdict: nil, version: 2),                // nobody judged
        Make.attempt(verdict: .fail, version: 2, motif: Make.otherMotif),
        Make.attempt(item: "i1", verdict: .fail, version: 2),
    ])
    let stats = HistoryItemStats(runs: [run], motifID: Make.motif, contentVersion: 2)
    XCTAssertEqual(stats.recentVerdicts(itemID: "i0"), [.pass])
    XCTAssertEqual(stats.recentVerdicts(itemID: "i1"), [.fail])
}
func testWindow() {
    let attempts = (0..<25).map { Make.attempt(verdict: $0 < 5 ? .fail : .pass) }
    let run = Make.run(day: Make.day(22), attempts: attempts)
    XCTAssertEqual(HistoryItemStats(runs: [run], motifID: Make.motif, contentVersion: 1).recentVerdicts(itemID: "i0"),
                   Array(repeating: .pass, count: 20))
    let three = HistoryItemStats(runs: [run], motifID: Make.motif, contentVersion: 1, window: 3)
    XCTAssertEqual(three.recentVerdicts(itemID: "i0").count, 3)
    let zero = HistoryItemStats(runs: [run], motifID: Make.motif, contentVersion: 1, window: 0)
    XCTAssertEqual(zero.recentVerdicts(itemID: "i0"), [])
}
```

- [ ] **Step 2: Write `HistoryItemStats.swift`.** The `init` builds one dictionary from item ID to verdict list, so `recentVerdicts` is a lookup.
- [ ] **Step 3: Trace each assertion by hand.**
- [ ] **Step 4: Static review.**
- [ ] **Step 5: Commit.** Message: `feat(store): task 5 item statistics`.

---

### Task 6: Trends

**Files:**
- Create: `Packages/PracticeStore/Sources/PracticeStore/Trend.swift`
- Create: `Packages/PracticeStore/Tests/PracticeStoreTests/TrendTests.swift`

**Interfaces — Consumes:** `RunRecord`, `AttemptRecord` (Task 3). `LocalDay` (Task 2). `Make` (Task 3).

**Interfaces — Produces:**

```swift
public enum TrendMetric: String, CaseIterable, Sendable {
    case score, passRate, accuracy, highestClean, meanTimingErrorMs, timingDeviationMs,
         meanResponseTimeMs, meanGapDriftBpm, attemptCount, practiceSeconds
}

public struct TrendPoint: Equatable, Sendable {
    public let runID: UUID
    public let day: LocalDay
    public let contentVersion: Int
    public let value: Double
}

public struct LabelAccuracy: Equatable, Sendable {
    public let label: String
    public let attempts: Int               // attempts with a verdict
    public let passes: Int
}

public enum Trend {
    /// One point per run that has data for the metric, in the order of `startedAt`.
    /// A `contentVersion` of nil uses every version.
    public static func points(runs: [RunRecord], motifID: UUID, metric: TrendMetric, contentVersion: Int?) -> [TrendPoint]
    /// One row per label, in the order of the label text.
    public static func labelAccuracy(runs: [RunRecord], motifID: UUID, contentVersion: Int?) -> [LabelAccuracy]
}
```

The value of a point comes from the attempts of the run that match the motif and the version filter. Extra attempts are included. A run with no matching attempt gives no point. The `contentVersion` of a point is the version of its first matching attempt.

| Metric | Value | No point if |
|---|---|---|
| `score` | Mean of `result.score` | No attempt has a score |
| `passRate` | `pass` verdicts divided by attempts with a verdict | No attempt has a verdict |
| `accuracy` | Measurements with `correct == true`, divided by measurements with a `targetIndex` and a `correct` value | No such measurement |
| `highestClean` | Highest `value` among attempts with a `pass` verdict | No `pass` verdict |
| `meanTimingErrorMs` | Mean of `timingErrorMs` over all measurements | No value |
| `timingDeviationMs` | Population standard deviation of the same values | Fewer than 2 values |
| `meanResponseTimeMs` | Mean of `responseTimeMs` over all measurements | No value |
| `meanGapDriftBpm` | Mean of `gapDriftBpm` over the attempts | No value |
| `attemptCount` | Number of matching attempts | Never |
| `practiceSeconds` | Sum of `seconds` | Never |

Each metric that reads a `Double` skips a value that is NaN or infinite, as if it were `nil`.

`labelAccuracy` uses the attempts with a `label` and a verdict, over all runs.

- [ ] **Step 1: Write the tests.**

```swift
private func value(_ metric: TrendMetric, _ attempts: [AttemptRecord]) -> Double? {
    Trend.points(runs: [Make.run(day: Make.day(22), attempts: attempts)], motifID: Make.motif,
                 metric: metric, contentVersion: nil).first?.value
}

func testScoreAndPassRate() {
    let a = [Make.attempt(verdict: .pass, score: 80), Make.attempt(verdict: .fail, score: 60), Make.attempt()]
    XCTAssertEqual(value(.score, a), 70)
    XCTAssertEqual(value(.passRate, a), 0.5)
    XCTAssertEqual(value(.attemptCount, a), 3)
    XCTAssertEqual(value(.practiceSeconds, a), 6)
    XCTAssertNil(value(.score, [Make.attempt()]))
    XCTAssertNil(value(.passRate, [Make.attempt()]))
}
func testHighestCleanUsesPassedAttemptsOnly() {
    let a = [Make.attempt(verdict: .pass, value: 100), Make.attempt(verdict: .pass, value: 120),
             Make.attempt(verdict: .fail, value: 140), Make.attempt(verdict: .pass, value: 110)]
    XCTAssertEqual(value(.highestClean, a), 120)
    XCTAssertNil(value(.highestClean, [Make.attempt(verdict: .fail, value: 140)]))
}
func testTimingMetrics() {
    let a = [Make.attempt(measurements: [Make.timing(10)]), Make.attempt(measurements: [Make.timing(30)])]
    XCTAssertEqual(value(.meanTimingErrorMs, a), 20)
    XCTAssertEqual(value(.timingDeviationMs, a)!, 10, accuracy: 1e-9)
    XCTAssertNil(value(.timingDeviationMs, [Make.attempt(measurements: [Make.timing(10)])]))
}
func testAccuracyResponseTimeAndGapDrift() {
    let extra = PracticeModel.Measurement(targetIndex: nil, correct: nil, centsError: nil, timingErrorMs: nil, responseTimeMs: nil)
    let wrong = PracticeModel.Measurement(targetIndex: 1, correct: false, centsError: nil, timingErrorMs: nil, responseTimeMs: 900)
    let right = PracticeModel.Measurement(targetIndex: 0, correct: true, centsError: nil, timingErrorMs: nil, responseTimeMs: 700)
    let a = [Make.attempt(measurements: [right, wrong, extra], gapDrift: 2), Make.attempt(gapDrift: -1)]
    XCTAssertEqual(value(.accuracy, a), 0.5)
    XCTAssertEqual(value(.meanResponseTimeMs, a), 800)
    XCTAssertEqual(value(.meanGapDriftBpm, a), 0.5)
}
func testAValueThatIsNotFiniteIsSkipped() {                                    // Review Focus 2
    let a = [Make.attempt(score: .nan, measurements: [Make.timing(.infinity)]),
             Make.attempt(score: 50, measurements: [Make.timing(10)])]
    XCTAssertEqual(value(.score, a), 50)
    XCTAssertEqual(value(.meanTimingErrorMs, a), 10)
}
func testOnePointPerRunInTimeOrderWithTheVersionFilter() {
    let old = Make.run(day: Make.day(20), attempts: [Make.attempt(score: 40, version: 1)])
    let new = Make.run(day: Make.day(22), attempts: [Make.attempt(score: 90, version: 2)])
    let other = Make.run(day: Make.day(21), attempts: [Make.attempt(score: 10, motif: Make.otherMotif)])
    let all = Trend.points(runs: [new, other, old], motifID: Make.motif, metric: .score, contentVersion: nil)
    XCTAssertEqual(all.map(\.value), [40, 90])
    XCTAssertEqual(all.map(\.contentVersion), [1, 2])
    XCTAssertEqual(all.map(\.day), [Make.day(20), Make.day(22)])
    XCTAssertEqual(all.map(\.runID), [old.id, new.id])
    let current = Trend.points(runs: [new, other, old], motifID: Make.motif, metric: .score, contentVersion: 2)
    XCTAssertEqual(current.map(\.value), [90])
}
func testLabelAccuracy() {
    let run = Make.run(day: Make.day(22), attempts: [
        Make.attempt(verdict: .pass, label: "min7"), Make.attempt(verdict: .fail, label: "min7"),
        Make.attempt(verdict: .pass, label: "maj7"), Make.attempt(verdict: nil, label: "maj7"),
        Make.attempt(verdict: .pass),
    ])
    XCTAssertEqual(Trend.labelAccuracy(runs: [run], motifID: Make.motif, contentVersion: nil),
                   [LabelAccuracy(label: "maj7", attempts: 1, passes: 1), LabelAccuracy(label: "min7", attempts: 2, passes: 1)])
}
```

- [ ] **Step 2: Write `Trend.swift`.**
- [ ] **Step 3: Trace each assertion by hand.** Do the arithmetic of the standard deviation.
- [ ] **Step 4: Static review.**
- [ ] **Step 5: Commit.** Message: `feat(store): task 6 trends`.

---

### Task 7: The history file

**Files:**
- Create: `Packages/PracticeStore/Sources/PracticeStore/HistoryStore.swift`
- Create: `Packages/PracticeStore/Tests/PracticeStoreTests/HistoryStoreTests.swift`

**Interfaces — Consumes:** `RunRecord` (Task 3). `Schedule`, `LocalDay`, `StoreDefaults.formatVersion` (Task 2). `Streak.count(completedDays:schedule:today:)` (Task 4). `Make` (Task 3).

**Interfaces — Produces:**

```swift
public struct RoutineSchedule: Equatable, Codable, Sendable {
    public let routineID: UUID
    public let schedule: Schedule
}

public struct HistoryFile: Equatable, Codable, Sendable {
    public var formatVersion: Int
    public var runs: [RunRecord]
    public var schedules: [RoutineSchedule]
    public static let empty: HistoryFile       // formatVersion 1, no runs, no schedules
}

public enum StoreError: Error, Equatable {
    case unreadable                            // the file exists and does not decode
    case newerFormat(Int)                      // the file has a higher formatVersion
    case writeFailed
}

public final class HistoryStore {
    public private(set) var file: HistoryFile
    public init(url: URL) throws               // no file at the URL gives HistoryFile.empty
    public func add(_ run: RunRecord) throws   // a run with a known id replaces the stored run
    public func runs(routineID: UUID) -> [RunRecord]            // in the order of startedAt
    public func schedule(routineID: UUID) -> Schedule           // .everyDay if none is stored
    public func setSchedule(_ schedule: Schedule, routineID: UUID) throws
    public func streak(routineID: UUID, today: LocalDay) -> Int
    public func eraseHistory(routineID: UUID) throws
    public func eraseAll() throws
}
```

The rules:

- `init` reads the file once. It first decodes only `formatVersion`. A number higher than `StoreDefaults.formatVersion` throws `.newerFormat` with that number. Each other decode error throws `.unreadable`. `init` never writes.
- Each command that changes data builds the new `HistoryFile` value, writes it, and assigns it to `file` only after the write succeeds. A write error throws `.writeFailed` and leaves `file` as it was.
- The write creates the parent folder if it does not exist, and uses `Data.write(to:options:)` with `.atomic`.
- The encoder uses `.sortedKeys`. The encoder and the decoder both use the non-conforming float strategy `.convertToString(positiveInfinity: "inf", negativeInfinity: "-inf", nan: "nan")`. The date strategy is the default.
- `streak` uses the days of the runs of the routine with `streakEligible == true`, and the schedule of the routine.
- `eraseHistory` erases the runs of one routine. `eraseAll` erases all runs. Neither changes a schedule.
- The class has no lock. The host calls it from one thread.

Each test uses its own file: `FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathComponent("history.json")`. The parent folder does not exist at the start. `tearDown` erases the folder.

- [ ] **Step 1: Write the tests.**

```swift
func testNoFileGivesAnEmptyStoreAndWritesNothing() throws {
    let store = try HistoryStore(url: url)
    XCTAssertEqual(store.file, .empty)
    XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
}
func testAddedRunsAreReadByANewStore() throws {
    let late = Make.run(day: Make.day(22), attempts: [Make.attempt(verdict: .pass, score: 80)])
    let early = Make.run(day: Make.day(21))
    let other = Make.run(day: Make.day(22), routine: Make.otherRoutine)
    let store = try HistoryStore(url: url)
    try store.add(late); try store.add(early); try store.add(other)
    let again = try HistoryStore(url: url)
    XCTAssertEqual(again.runs(routineID: Make.routine), [early, late])
    XCTAssertEqual(again.runs(routineID: Make.otherRoutine), [other])
    XCTAssertEqual(again.file.formatVersion, 1)
}
func testARunSavedTwiceIsStoredOnce() throws {                                 // Review Focus 4
    let id = UUID()
    let store = try HistoryStore(url: url)
    try store.add(Make.run(day: Make.day(22), id: id, score: 10))
    try store.add(Make.run(day: Make.day(22), id: id, score: 20))
    XCTAssertEqual(store.file.runs.count, 1)
    XCTAssertEqual(store.file.runs[0].score, 20)
}
func testABrokenFileThrowsAndStaysAsItIs() throws {                            // Review Focus 1
    let bytes = Data("{ not json".utf8)
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try bytes.write(to: url)
    XCTAssertThrowsError(try HistoryStore(url: url)) { XCTAssertEqual($0 as? StoreError, .unreadable) }
    XCTAssertEqual(try Data(contentsOf: url), bytes)
}
func testAFileOfANewerFormatIsRefused() throws {
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data(#"{"formatVersion":2,"runs":[],"schedules":[],"somethingNew":true}"#.utf8).write(to: url)
    XCTAssertThrowsError(try HistoryStore(url: url)) { XCTAssertEqual($0 as? StoreError, .newerFormat(2)) }
}
func testAScoreThatIsNotFiniteIsSavedAndRead() throws {                        // Review Focus 2
    let store = try HistoryStore(url: url)
    try store.add(Make.run(day: Make.day(22), score: .infinity, attempts: [Make.attempt(score: .nan)]))
    let again = try HistoryStore(url: url)
    XCTAssertEqual(again.file.runs[0].score, .infinity)
    XCTAssertTrue(again.file.runs[0].attempts[0].result.score!.isNaN)
}
func testScheduleAndStreak() throws {
    let store = try HistoryStore(url: url)
    XCTAssertEqual(store.schedule(routineID: Make.routine), .everyDay)
    try store.add(Make.run(day: Make.day(20)))
    try store.add(Make.run(day: Make.day(21), eligible: false))
    try store.add(Make.run(day: Make.day(22)))
    try store.add(Make.run(day: Make.day(21), routine: Make.otherRoutine))
    XCTAssertEqual(store.streak(routineID: Make.routine, today: Make.day(22)), 1)
    XCTAssertEqual(store.streak(routineID: Make.otherRoutine, today: Make.day(22)), 1)
    try store.setSchedule(Schedule(weekdays: [1, 3]), routineID: Make.routine)   // Sunday and Tuesday
    try store.setSchedule(Schedule(weekdays: [1, 3]), routineID: Make.routine)
    let again = try HistoryStore(url: url)
    XCTAssertEqual(again.file.schedules.count, 1)
    XCTAssertEqual(again.schedule(routineID: Make.routine), Schedule(weekdays: [1, 3]))
    XCTAssertEqual(again.streak(routineID: Make.routine, today: Make.day(22)), 2)
}
func testErase() throws {
    let store = try HistoryStore(url: url)
    try store.add(Make.run(day: Make.day(22)))
    try store.add(Make.run(day: Make.day(22), routine: Make.otherRoutine))
    try store.setSchedule(Schedule(weekdays: [2]), routineID: Make.routine)
    try store.eraseHistory(routineID: Make.routine)
    XCTAssertEqual(store.runs(routineID: Make.routine), [])
    XCTAssertEqual(store.runs(routineID: Make.otherRoutine).count, 1)
    XCTAssertEqual(store.schedule(routineID: Make.routine), Schedule(weekdays: [2]))
    try store.eraseAll()
    let again = try HistoryStore(url: url)
    XCTAssertEqual(again.file.runs, [])
    XCTAssertEqual(again.schedule(routineID: Make.routine), Schedule(weekdays: [2]))
}
```

In `testScheduleAndStreak`, day 20 is a Sunday and day 22 is a Tuesday. With the schedule Sunday and Tuesday, day 21 is not due, so both eligible days count.

- [ ] **Step 2: Write `HistoryStore.swift`.**
- [ ] **Step 3: Trace each assertion by hand.** Make sure that no code path of `init` writes, and that each change assigns `file` after the write.
- [ ] **Step 4: Static review.**
- [ ] **Step 5: Commit.** Message: `feat(store): task 7 history file`.

---

## What Plan 4 Gets From This Plan

- The app converts `AttemptEvent`, `LapEvent`, `SkipEvent`, and `RunSummary` to records. `PassKind` and `SkipReason` convert by raw value.
- The app fills `unit` from the kind of the time base, `label` from the answer label of the intended target, `seconds` from `promptSeconds + listenSeconds`, and `evaluatorKind` and `scoreSettings` from the evaluator of the effective motif.
- The app builds a `HistoryItemStats` per motif and gives it to the runner as `ItemStats`.
- The app decides what to do after `StoreError.unreadable`. The store never erases a file that it cannot read.
- The app owns the recompute of scores and the saved state of a paused run.
