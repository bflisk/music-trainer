import Foundation
import MusicCore
import PracticeModel

/// Runs one routine. All run state lives here. The definition types never change.
public final class RoutineRunner {
    /// State of a slot for the whole run.
    private struct SlotRun {
        let motif: PracticeModel.Motif
        let items: [PoolItem]
        var selectorState: SelectorState
    }

    /// State of one visit of a slot.
    private struct Visit {
        var progression: ProgressionState
        var progress: MotifProgress
        var motifLap: Int
        var attemptsInLap: Int
        var firstAttemptTime: Double?
        var countIn: Bool
        var rest: Bool
    }

    private struct InProgress {
        let plan: AttemptPlan
        let timeBase: TimeBase
    }

    public private(set) var status: RunStatus = .ready
    public private(set) var attempts: [AttemptEvent] = []
    public private(set) var laps: [LapEvent] = []
    public private(set) var skips: [SkipEvent] = []

    private let routine: Routine
    private let settings: RunSettings
    private let clock: any RunClock
    private let route: any AudioRoute
    private let media: any MediaLibrary
    private let stats: (any ItemStats)?
    private var random: any RandomSource

    private var slotRuns: [SlotRun] = []
    private var routineLap = 1
    private var slotIndex = 0
    private var visit: Visit?
    private var current: InProgress?

    public init(routine: Routine, library: MotifLibrary, registry: PartRegistry, settings: RunSettings,
                clock: any RunClock, route: any AudioRoute, media: any MediaLibrary,
                stats: (any ItemStats)?, random: any RandomSource) throws {
        guard routine.laps >= 1, routine.laps <= Routine.maximumLaps, !routine.slots.isEmpty else {
            throw RunnerError.invalidRoutine
        }
        self.routine = routine
        self.settings = settings
        self.clock = clock
        self.route = route
        self.media = media
        self.stats = stats
        self.random = random
        var runs: [SlotRun] = []
        for slot in routine.slots {
            let motif = try routine.effectiveMotif(for: slot, library: library, registry: registry)
            let items = motif.pool.expanded(for: routine.instrument).items
            runs.append(SlotRun(motif: motif, items: items, selectorState: .start))
        }
        self.slotRuns = runs
    }

    // MARK: Flow

    public func next() -> Segment {
        if status == .finished || status == .quit { return .finished }
        if let running = current { return .attempt(running.plan) }
        status = .running
        while true {
            let run = slotRuns[slotIndex]
            let motif = run.motif
            var v = visit ?? beginVisit(motif)

            // Step 1: the elapsed time of the visit.
            if let first = v.firstAttemptTime {
                v.progress.elapsedSeconds = clock.now - first
            } else {
                v.progress.elapsedSeconds = 0
            }

            // Step 2: the end condition.
            if motif.endCondition.isComplete(v.progress) {
                if leaveSlot() { return .finished }
                continue
            }

            // Step 3: the progression.
            let step = motif.progression.next(&v.progression)
            switch step {
            case .lapComplete:
                if v.attemptsInLap == 0 {
                    if leaveSlot() { return .finished }
                    continue
                }
                let extra = motif.endCondition.isComplete(withoutExtras(v.progress))
                laps.append(LapEvent(
                    slotIndex: slotIndex, routineLap: routineLap, motifLap: v.motifLap,
                    attempts: v.attemptsInLap, highestClean: v.progression.highestClean,
                    succeeded: v.progression.succeeded, isExtra: extra))
                let hadManyAttempts = v.attemptsInLap > 1
                v.progress.lapsCompleted += 1
                v.motifLap += 1
                v.attemptsInLap = 0
                v.progression = motif.progression.begin(
                    base: motif.timeBase.baseValue, holdAtEnd: motif.endCondition.isTimeBased)
                if hadManyAttempts {
                    v.countIn = true
                    v.rest = false
                }
                visit = v
                continue

            case .attempt(let value):
                // Step 4: the count-in.
                if v.countIn {
                    v.countIn = false
                    v.rest = false
                    let seconds = Transport.countInSeconds(motif.timeBase)
                    if seconds > 0 {
                        visit = v
                        return .countIn(seconds: seconds)
                    }
                }

                // Step 5: the rest.
                if v.rest {
                    v.rest = false
                    let seconds = Transport.restSeconds(motif.timeBase, poolCount: run.items.count)
                    if seconds > 0 {
                        visit = v
                        return .rest(seconds: seconds)
                    }
                }

                // Step 6: the plan.
                var selectorState = run.selectorState
                let picked = motif.selector.pick(
                    from: run.items, state: &selectorState, stats: stats, random: &random)
                slotRuns[slotIndex].selectorState = selectorState
                guard let pickedIndex = picked, pickedIndex >= 0, pickedIndex < run.items.count else {
                    // Task 10 defines what happens when the selector returns nil. For now the runner leaves the slot.
                    visit = nil
                    if leaveSlot() { return .finished }
                    continue
                }
                let plan = makePlan(motif: motif, item: run.items[pickedIndex], value: value, visit: v)
                if v.firstAttemptTime == nil { v.firstAttemptTime = clock.now }
                visit = v
                current = InProgress(plan: plan, timeBase: motif.timeBase.withBaseValue(value))
                return .attempt(plan)
            }
        }
    }

    public func finishAttempt(_ performance: Performance, responseTimeMs: Double?) {
        guard let running = current, var v = visit else { return }
        let motif = slotRuns[running.plan.slotIndex].motif
        let context = GradeContext(
            timeBase: running.timeBase, instrument: routine.instrument,
            selfGrade: nil, responseTimeMs: responseTimeMs)
        let result = motif.evaluator.grade(performance, target: running.plan.gradedTarget, context: context)
        motif.progression.record(result, state: &v.progression)
        v.attemptsInLap += 1
        v.rest = true
        visit = v
        attempts.append(AttemptEvent(
            plan: running.plan, result: result,
            counted: isCounted(performance, plan: running.plan, motif: motif),
            micClosedByRule: false, gapDriftBpm: nil))
        current = nil
    }

    public func more() {
        guard status == .running, var v = visit else { return }
        if slotRuns[slotIndex].motif.endCondition.isTimeBased {
            v.progress.extraSeconds += settings.moreSeconds
        } else {
            v.progress.extraLaps += settings.moreLaps
        }
        visit = v
    }

    // MARK: Helpers

    private func beginVisit(_ motif: PracticeModel.Motif) -> Visit {
        Visit(
            progression: motif.progression.begin(
                base: motif.timeBase.baseValue, holdAtEnd: motif.endCondition.isTimeBased),
            progress: .start, motifLap: 1, attemptsInLap: 0, firstAttemptTime: nil, countIn: true, rest: false)
    }

    /// Ends the visit and moves to the next slot. Returns true if the run is finished.
    private func leaveSlot() -> Bool {
        visit = nil
        slotIndex += 1
        if slotIndex >= slotRuns.count {
            slotIndex = 0
            routineLap += 1
            if routineLap > routine.laps {
                status = .finished
                return true
            }
        }
        return false
    }

    private func withoutExtras(_ progress: MotifProgress) -> MotifProgress {
        var copy = progress
        copy.extraLaps = 0
        copy.extraSeconds = 0
        return copy
    }

    private func makePlan(motif: PracticeModel.Motif, item: PoolItem, value: Double, visit v: Visit) -> AttemptPlan {
        let timeBase = motif.timeBase.withBaseValue(value)
        return AttemptPlan(
            slotIndex: slotIndex, motifID: motif.id, contentVersion: motif.contentVersion,
            routineLap: routineLap, motifLap: v.motifLap, itemID: item.id,
            target: item.target, gradedTarget: item.target, referencePitch: nil,
            value: value, base: motif.timeBase.baseValue, passKind: .normal,
            micOpen: motif.response.provides.contains(.notesPerformance),
            isExtra: motif.endCondition.isComplete(withoutExtras(v.progress)),
            promptSeconds: Transport.promptSeconds(
                target: item.target, timeBase: timeBase, prompt: motif.prompt, settings: settings),
            listenSeconds: Transport.listenSeconds(target: item.target, timeBase: timeBase, prompt: motif.prompt),
            acceptedLabels: [], buttons: [])
    }

    private func isCounted(_ performance: Performance, plan: AttemptPlan, motif: PracticeModel.Motif) -> Bool {
        if plan.micOpen {
            if case .notes(let notes) = performance { return !notes.isEmpty }
            return false
        }
        if motif.response.provides.contains(.choicePerformance) {
            if case .choice = performance { return true }
            return false
        }
        return true
    }
}
