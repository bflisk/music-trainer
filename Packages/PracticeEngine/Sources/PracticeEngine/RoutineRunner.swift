import Foundation
import MusicCore
import PracticeModel

/// Runs one routine. All run state lives here. The definition types never change.
public final class RoutineRunner {
    /// State of a slot for the whole run.
    private struct SlotRun {
        let motif: PracticeModel.Motif
        let items: [PoolItem]
        let labels: [String]
        var selectorState: SelectorState
        var passCounter = 0
        /// The verdicts of this run by item ID. The selector reads them after the caller stats.
        var verdicts: [String: [Verdict]] = [:]
    }

    /// The stats of the caller joined with the verdicts of the current run.
    private struct JoinedStats: ItemStats {
        let base: (any ItemStats)?
        let overlay: [String: [Verdict]]

        func recentVerdicts(itemID: String) -> [Verdict] {
            (base?.recentVerdicts(itemID: itemID) ?? []) + (overlay[itemID] ?? [])
        }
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
        /// True if the last attempt that started in the open lap was an extra attempt.
        var lastAttemptExtra = false
    }

    private struct InProgress {
        let plan: AttemptPlan
        let timeBase: TimeBase
    }

    /// A self-graded attempt that waits for the tap of the user. It has no event yet.
    private struct Waiting {
        let running: InProgress
        let heard: Performance
        let responseTimeMs: Double?
        let micClosed: Bool
        let counted: Bool
        let lapSerial: Int
        var verdict: Verdict?
    }

    public private(set) var status: RunStatus = .ready
    public private(set) var wasPaused: Bool = false
    public private(set) var attempts: [AttemptEvent] = []
    public private(set) var laps: [LapEvent] = []
    public private(set) var skips: [SkipEvent] = []

    private let routine: Routine
    private let settings: RunSettings
    private let clock: any RunClock
    private let route: any AudioRoute
    private let media: any MediaLibrary
    private let stats: [UUID: any ItemStats]
    private var random: any RandomSource

    private var slotRuns: [SlotRun] = []
    private var routineLap = 1
    private var slotIndex = 0
    private var visit: Visit?
    private var current: InProgress?
    private var lapSerial = 0
    private var waiting: Waiting?
    private var pausedAt: Double?

    /// `stats` is keyed by motif ID: the selector of a slot reads the entry of its motif. A motif with no entry has no history.
    public init(routine: Routine, library: MotifLibrary, registry: PartRegistry, settings: RunSettings,
                clock: any RunClock, route: any AudioRoute, media: any MediaLibrary,
                stats: [UUID: any ItemStats], random: any RandomSource) throws {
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
            let expansion = motif.pool.expanded(for: routine.instrument)
            runs.append(SlotRun(motif: motif, items: expansion.items, labels: expansion.labels, selectorState: .start))
        }
        self.slotRuns = runs
    }

    // MARK: Flow

    /// Returns the next segment.
    /// A self-graded attempt waits for the tap of the user until the next `finishAttempt`, `pause`, or `quit`. At the end of a run, `next()` leaves it open and `summary()` closes it.
    /// The host must call `more()` and `selfGrade()` before the `next()` that follows the final attempt of a motif.
    /// That `next()` closes the last lap and leaves the slot. It can also finish the run.
    public func next() -> Segment {
        if status == .paused { return .rest(seconds: 0, timeBase: slotRuns[slotIndex].motif.timeBase) }
        if status == .finished || status == .quit { return .finished }
        return advance()
    }

    private func advance() -> Segment {
        if let running = current {
            // After a resume, the kept plan comes after a count-in.
            if var v = visit, v.countIn {
                v.countIn = false
                visit = v
                let seconds = Transport.countInSeconds(running.timeBase)
                if seconds > 0 { return .countIn(seconds: seconds, timeBase: running.timeBase) }
            }
            return .attempt(running.plan)
        }
        status = .running
        while true {
            let run = slotRuns[slotIndex]
            let motif = run.motif
            if visit == nil, let skipped = skipForMissingMedia(run) { return skipped }
            var v = visit ?? beginVisit(motif)

            // Step 1: the elapsed time of the visit.
            if let first = v.firstAttemptTime {
                v.progress.elapsedSeconds = clock.now - first
            } else {
                v.progress.elapsedSeconds = 0
            }

            // Step 2: the end condition.
            if motif.endCondition.isComplete(v.progress) {
                recordFinalLap(v)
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
                laps.append(LapEvent(
                    slotIndex: slotIndex, routineLap: routineLap, motifLap: v.motifLap,
                    attempts: v.attemptsInLap, highestClean: v.progression.highestClean,
                    succeeded: v.progression.succeeded, isExtra: v.lastAttemptExtra))
                let hadManyAttempts = v.attemptsInLap > 1
                lapSerial += 1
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
                let timeBase = motif.timeBase.withBaseValue(value)
                // Step 4: the count-in.
                if v.countIn {
                    v.countIn = false
                    v.rest = false
                    let seconds = Transport.countInSeconds(motif.timeBase)
                    if seconds > 0 {
                        visit = v
                        return .countIn(seconds: seconds, timeBase: timeBase)
                    }
                }

                // Step 5: the rest.
                if v.rest {
                    v.rest = false
                    let seconds = Transport.restSeconds(timeBase, poolCount: run.items.count)
                    if seconds > 0 {
                        visit = v
                        return .rest(seconds: seconds, timeBase: timeBase)
                    }
                }

                // Step 6: the plan.
                var selectorState = run.selectorState
                let joined = JoinedStats(base: stats[motif.id], overlay: slotRuns[slotIndex].verdicts)
                let picked = motif.selector.pick(
                    from: run.items, state: &selectorState, stats: joined, random: &random)
                slotRuns[slotIndex].selectorState = selectorState
                guard let pickedIndex = picked, pickedIndex >= 0, pickedIndex < run.items.count else {
                    return recordSkip(reason: .emptyPool)   // no item of the pool can be chosen
                }
                let plan = makePlan(motif: motif, item: run.items[pickedIndex], value: value, visit: v)
                if v.firstAttemptTime == nil { v.firstAttemptTime = clock.now }
                v.lastAttemptExtra = plan.isExtra
                visit = v
                current = InProgress(plan: plan, timeBase: timeBase)
                return .attempt(plan)
            }
        }
    }

    /// Records the end of the attempt in progress. The call has no effect unless the run is running.
    public func finishAttempt(_ performance: Performance, responseTimeMs: Double?) {
        guard status == .running else { return }
        if current != nil { finalizeWaiting() }
        guard let running = current, var v = visit else { return }
        let motif = slotRuns[running.plan.slotIndex].motif
        let needsMic = motif.response.provides.contains(.notesPerformance)
        let micClosed = needsMic && !running.plan.micOpen
        var heard = performance
        if micClosed {
            heard = .none
        } else if case .choice(let label) = performance, running.plan.acceptedLabels.contains(label) {
            heard = .choice(running.plan.target.answerLabel)
        }
        if motif.evaluator.usesSelfGrade {
            // The attempt counts for the lap now. Its event waits for the tap of the user.
            motif.progression.record(.ungraded, state: &v.progression)
            v.attemptsInLap += 1
            v.rest = true
            visit = v
            waiting = Waiting(
                running: running, heard: heard, responseTimeMs: responseTimeMs, micClosed: micClosed,
                counted: isCounted(performance, plan: running.plan, motif: motif),
                lapSerial: lapSerial, verdict: nil)
            current = nil
            return
        }
        let context = GradeContext(
            timeBase: running.timeBase, instrument: routine.instrument,
            selfGrade: nil, responseTimeMs: responseTimeMs)
        let result = motif.evaluator.grade(heard, target: running.plan.gradedTarget, context: context)
        motif.progression.record(result, state: &v.progression)
        recordVerdict(result, plan: running.plan)
        v.attemptsInLap += 1
        v.rest = true
        visit = v
        attempts.append(AttemptEvent(
            plan: running.plan, result: result,
            counted: isCounted(performance, plan: running.plan, motif: motif),
            micClosedByRule: micClosed, gapDriftBpm: gapDriftBpm(running: running, result: result)))
        current = nil
    }

    /// Sets the verdict of the waiting attempt. A second tap replaces the first. Nothing waits: no change.
    public func selfGrade(_ verdict: Verdict) {
        waiting?.verdict = verdict
    }

    /// Voids the attempt in progress. The runner keeps its plan.
    public func pause() {
        guard status == .running else { return }
        finalizeWaiting()
        status = .paused
        wasPaused = true
        pausedAt = clock.now
    }

    /// Returns false if the run is not paused, or if the pause was longer than the resume limit. A long pause ends the run as a quit.
    public func resume() -> Bool {
        guard status == .paused, let started = pausedAt else { return false }
        pausedAt = nil
        let length = clock.now - started
        if length > settings.resumeLimitSeconds {
            status = .quit
            return false
        }
        if var v = visit {
            if let first = v.firstAttemptTime { v.firstAttemptTime = first + length }
            v.countIn = true
            visit = v
        }
        status = .running
        return true
    }

    public func quit() {
        if status == .finished || status == .quit { return }
        finalizeWaiting()
        status = .quit
    }

    /// Adds the extra laps or the extra seconds of the "more" button to the active motif.
    /// The host must call it before the `next()` that follows the final attempt of a motif.
    /// That `next()` leaves the slot, so a later call adds laps to the next motif, or has no effect after the last motif.
    public func more() {
        guard status == .running, var v = visit else { return }
        if slotRuns[slotIndex].motif.endCondition.isTimeBased {
            v.progress.extraSeconds += settings.moreSeconds
        } else {
            v.progress.extraLaps += settings.moreLaps
        }
        visit = v
    }

    /// The slots whose motif needs the mic and plays app audio in at least one pass kind, if the route has no headphones.
    public func slotsNeedingHeadphones() -> [Int] {
        if route.headphones { return [] }
        var result: [Int] = []
        for (index, run) in slotRuns.enumerated() {
            let motif = run.motif
            guard motif.response.provides.contains(.notesPerformance) else { continue }
            var kinds: [PassKind] = [.normal]
            if let counts = passCounts(motif.prompt), counts.audible + counts.silent > 0 {
                kinds = []
                if counts.audible > 0 { kinds.append(.audible) }
                if counts.silent > 0 { kinds.append(.silent) }
            }
            if kinds.contains(where: { self.hasAppAudio(motif, passKind: $0) }) { result.append(index) }
        }
        return result
    }

    /// The summary of the run so far. The score is nil if the run paused or did not finish.
    /// Call it after `next()` returns `.finished`. For a finished run, `summary()` closes the waiting self-graded attempt first.
    public func summary() -> RunSummary {
        if status == .finished { finalizeWaiting() }
        var slotScores: [Double?] = []
        var withoutPoints = 0
        for (index, run) in slotRuns.enumerated() {
            guard run.motif.evaluator.earnsPoints else {
                slotScores.append(nil)
                withoutPoints += 1
                continue
            }
            let goalRamp = run.motif.progression.requires.contains(.verdict)
            var total = 0.0
            for lap in laps where lap.slotIndex == index {
                let ofLap = attempts.filter {
                    $0.plan.slotIndex == lap.slotIndex && $0.plan.routineLap == lap.routineLap
                        && $0.plan.motifLap == lap.motifLap
                }
                total += RunScore.lapScore(attempts: ofLap, lap: lap, goalRamp: goalRamp)
            }
            slotScores.append(total)
        }
        let everyAttemptCounted = attempts.allSatisfy { $0.counted }
        let finished = status == .finished
        var score: Double?
        if finished && !wasPaused {
            score = slotScores.compactMap { $0 }.reduce(0, +)
        }
        return RunSummary(
            status: status, wasPaused: wasPaused, everyAttemptCounted: everyAttemptCounted,
            streakEligible: finished && everyAttemptCounted, score: score, slotScores: slotScores,
            motifsWithoutPoints: withoutPoints)
    }

    // MARK: Helpers

    /// Records the open lap of a visit when the end condition ends the visit, if no lap event covers its attempts.
    /// A lap count never leaves an open lap, because it ends the visit only after a lap closes.
    /// A time limit can leave an open lap with attempts. That lap is partial.
    /// The lap is extra if the last attempt that started in it was extra.
    private func recordFinalLap(_ v: Visit) {
        guard v.attemptsInLap > 0 else { return }
        let covered = laps.contains {
            $0.slotIndex == slotIndex && $0.routineLap == routineLap && $0.motifLap == v.motifLap
        }
        if covered { return }
        laps.append(LapEvent(
            slotIndex: slotIndex, routineLap: routineLap, motifLap: v.motifLap,
            attempts: v.attemptsInLap, highestClean: v.progression.highestClean,
            succeeded: v.progression.succeeded, isExtra: v.lastAttemptExtra))
    }

    /// Adds the verdict of an attempt to the verdicts of its slot for this run. An attempt with no verdict adds nothing.
    private func recordVerdict(_ result: AttemptResult, plan: AttemptPlan) {
        guard let verdict = result.verdict else { return }
        slotRuns[plan.slotIndex].verdicts[plan.itemID, default: []].append(verdict)
    }

    /// The drift in the gap of a metered phrase attempt, or nil in every other case.
    private func gapDriftBpm(running: InProgress, result: AttemptResult) -> Double? {
        guard case .metered = running.timeBase, case .phrase(let phrase) = running.plan.gradedTarget else { return nil }
        let options = running.timeBase.options
        let startBar = options.integer("gapStartBar", TimeBase.meteredOptions)
        guard startBar > 0 else { return nil }
        let barMs = Transport.barSeconds(running.timeBase) * 1000
        let gapStart = Double(startBar - 1) * barMs
        let gapEnd = gapStart + Double(options.integer("gapBars", TimeBase.meteredOptions)) * barMs
        let targetTimes = RhythmGrid(timeBase: running.timeBase).targetTimesMs(phrase)
        var errors: [Double] = []
        var times: [Double] = []
        for measurement in result.measurements {
            guard let index = measurement.targetIndex, index >= 0, index < targetTimes.count,
                  let error = measurement.timingErrorMs else { continue }
            let t = targetTimes[index]
            if t >= gapStart && t < gapEnd {
                errors.append(error)
                times.append(t)
            }
        }
        return GapDrift.bpm(
            errorsMs: errors, timesMs: times, tempo: running.plan.value, minimumNotes: settings.gapMinimumNotes)
    }

    /// Grades the waiting attempt with its verdict and appends its event. No-op if nothing waits.
    private func finalizeWaiting() {
        guard let w = waiting else { return }
        waiting = nil
        let plan = w.running.plan
        let motif = slotRuns[plan.slotIndex].motif
        let context = GradeContext(
            timeBase: w.running.timeBase, instrument: routine.instrument,
            selfGrade: w.verdict, responseTimeMs: w.responseTimeMs)
        let result = motif.evaluator.grade(w.heard, target: plan.gradedTarget, context: context)
        attempts.append(AttemptEvent(
            plan: plan, result: result, counted: w.counted, micClosedByRule: w.micClosed, gapDriftBpm: nil))
        recordVerdict(result, plan: plan)
        // With a verdict, in the same lap, and at the same step of the progression, the verdict now counts.
        guard w.verdict != nil, w.lapSerial == lapSerial, var v = visit else { return }
        var probe = v.progression
        guard case .attempt(let value) = motif.progression.next(&probe), value == plan.value else { return }
        motif.progression.record(result, state: &v.progression)
        v.progression.attemptsInLap -= 1       // the attempt counted once already
        visit = v
    }

    /// Appends a skip event for the current slot, leaves the slot, and returns the skipped segment.
    private func recordSkip(reason: SkipReason) -> Segment {
        let index = slotIndex
        skips.append(SkipEvent(slotIndex: index, routineLap: routineLap, motifID: slotRuns[index].motif.id, reason: reason))
        _ = leaveSlot()
        return .skipped(slotIndex: index)
    }

    /// On the first step of a visit: skips the slot if its pool is empty or a clip target of the pool has no media.
    private func skipForMissingMedia(_ run: SlotRun) -> Segment? {
        if run.items.isEmpty { return recordSkip(reason: .emptyPool) }
        for item in run.items {
            if case .clip(let clip) = item.target, media.resolve(clip.media) == nil {
                return recordSkip(reason: .missingMedia)
            }
        }
        return nil
    }

    /// The counts of audible and silent passes, or nil if the prompt has no such settings.
    private func passCounts(_ prompt: any Prompt) -> (audible: Int, silent: Int)? {
        let descriptors = type(of: prompt).descriptors
        guard descriptors.contains(where: { $0.key == "audiblePasses" }),
              descriptors.contains(where: { $0.key == "silentPasses" }) else { return nil }
        return (prompt.settings.integer("audiblePasses", descriptors), prompt.settings.integer("silentPasses", descriptors))
    }

    /// The pass kind of the next plan of the current slot. The counter of the slot grows by 1.
    private func nextPassKind(_ motif: PracticeModel.Motif) -> PassKind {
        guard let counts = passCounts(motif.prompt) else { return .normal }
        let counter = slotRuns[slotIndex].passCounter
        slotRuns[slotIndex].passCounter += 1
        let cycle = counts.audible + counts.silent
        if cycle <= 0 { return .normal }
        return counter % cycle < counts.audible ? .audible : .silent
    }

    private func hasAppAudio(_ motif: PracticeModel.Motif, passKind: PassKind) -> Bool {
        switch passKind {
        case .audible: return true
        case .silent: return false
        case .normal:
            if motif.prompt.provides.contains(.audibleDuringAnswer) { return true }
            return motif.timeBase.options.bool("audibleClick", TimeBase.meteredOptions)
        }
    }

    /// A root from the valid roots of the interval, chosen with the random source, and its answer. Nil if no root is valid.
    private func intervalRoot(semitones: Int, ascending: Bool) -> (root: Pitch, answer: Pitch)? {
        let range = routine.instrument.range
        let span = range.high.midi - range.low.midi
        guard span >= 0, semitones.magnitude <= UInt(span) else { return nil }
        let offset = ascending ? semitones : -semitones
        var roots: [Int] = []
        if range.low.midi <= range.high.midi {
            for midi in range.low.midi...range.high.midi where range.contains(Pitch(midi: midi + offset)) {
                roots.append(midi)
            }
        }
        if roots.isEmpty { return nil }
        let index = min(Int(random.nextUnit() * Double(roots.count)), roots.count - 1)
        let root = Pitch(midi: roots[index])
        return (root, root.transposed(by: offset))
    }

    private func beginVisit(_ motif: PracticeModel.Motif) -> Visit {
        lapSerial += 1
        return Visit(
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
        // The random source is used in this order: the selector, the root of an interval, the buttons.
        let passKind = nextPassKind(motif)
        let needsMic = motif.response.provides.contains(.notesPerformance)
        let micOpen = needsMic && (route.headphones || !hasAppAudio(motif, passKind: passKind))
        var gradedTarget = item.target
        var referencePitch: Pitch?
        if case .interval(let semitones, let ascending) = item.target,
           let found = intervalRoot(semitones: semitones, ascending: ascending) {
            referencePitch = found.root
            if needsMic { gradedTarget = .note(pitchClass: found.answer.pitchClass, octave: found.answer.octave) }
        }
        var acceptedLabels: [String] = []
        var buttons: [String] = []
        if motif.response.provides.contains(.choicePerformance) {
            acceptedLabels = ChoiceEvaluator.acceptedLabels(for: item.target, in: motif.pool.targets)
            buttons = TapQuiz.buttons(
                labels: slotRuns[slotIndex].labels, target: item.target.answerLabel, random: &random)
        }
        return AttemptPlan(
            slotIndex: slotIndex, motifID: motif.id, contentVersion: motif.contentVersion,
            routineLap: routineLap, motifLap: v.motifLap, itemID: item.id,
            target: item.target, gradedTarget: gradedTarget, referencePitch: referencePitch,
            value: value, base: motif.timeBase.baseValue, timeBase: timeBase, passKind: passKind,
            micOpen: micOpen,
            isExtra: motif.endCondition.isComplete(withoutExtras(v.progress)),
            promptSeconds: Transport.promptSeconds(
                target: item.target, timeBase: timeBase, prompt: motif.prompt, settings: settings),
            listenSeconds: Transport.listenSeconds(target: item.target, timeBase: timeBase, prompt: motif.prompt),
            acceptedLabels: acceptedLabels, buttons: buttons)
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
