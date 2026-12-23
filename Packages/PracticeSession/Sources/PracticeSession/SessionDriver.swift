import Foundation
import MusicCore
import PracticeModel
import PracticeEngine

/// Turns the segments of a runner into timed steps: an agenda of state changes, sounds that are scheduled ahead,
/// and the attempt reports. All times are on the time line.
public final class SessionDriver {
    private struct Entry {
        let time: Double
        let order: Int
        let action: () -> Void
    }

    public let runner: RoutineRunner
    public private(set) var state: DriverState = .initial
    public var onChange: ((DriverState) -> Void)?
    public var onFinish: ((RunSummary) -> Void)?

    private let motifs: [PracticeModel.Motif]
    private let instrument: Instrument
    private let settings: RunSettings
    private let route: any AudioRoute
    private let timeLine: any PracticeTimeLine
    private let output: any SoundOutput
    private let notes: any NoteSource
    private let defaults: SessionDefaults

    private var agenda: [Entry] = []
    private var order = 0
    private var started = false
    private var finished = false
    /// The time at which the next segment may start.
    private var cursor: Double = 0
    /// True if the last report was of a scoring attempt in a metered motif.
    private var scoringMetered = false
    private var visitKey: (slot: Int, lap: Int)?
    private var visitStart: Double = 0
    /// The extra laps and seconds of the "more" button. The control layer sets them.
    var extraLaps: Int = 0
    var extraSeconds: Double = 0
    /// The tap of a choice answer in the open window. The control layer sets it.
    var tappedChoice: (label: String, responseTimeMs: Double)?
    /// The attempt that is placed and not yet reported. `reportOrder` is the agenda order of its report.
    private struct Current {
        let plan: AttemptPlan
        let windowStart: Double
        var windowEnd: Double
        var reportOrder: Int
        var ended = false
    }
    private var current: Current?

    /// `motifs` are the effective motifs by slot index (`SessionSetup.effectiveMotifs`).
    public init(runner: RoutineRunner, motifs: [PracticeModel.Motif], instrument: Instrument, settings: RunSettings,
                route: any AudioRoute, timeLine: any PracticeTimeLine, output: any SoundOutput, notes: any NoteSource,
                defaults: SessionDefaults = .standard) {
        self.runner = runner
        self.motifs = motifs
        self.instrument = instrument
        self.settings = settings
        self.route = route
        self.timeLine = timeLine
        self.output = output
        self.notes = notes
        self.defaults = defaults
        notes.onNote = { [weak self] in self?.noteArrived() }
    }

    private var lead: Double { defaults.scheduleLeadMs / 1000 }

    public func start() {
        guard !started, state.phase == .ready else { return }
        started = true
        perform {
            cursor = timeLine.now + lead
            fetch()
        }
        pump()
    }

    // MARK: Agenda

    /// Runs the body. Calls `onChange` once if it changed the state.
    private func perform(_ body: () -> Void) {
        let before = state
        body()
        if state != before { onChange?(state) }
    }

    @discardableResult
    private func schedule(at time: Double, _ action: @escaping () -> Void) -> Int {
        order += 1
        agenda.append(Entry(time: time, order: order, action: action))
        return order
    }

    private func earliestIndex() -> Int? {
        var best: Int?
        for (index, entry) in agenda.enumerated() {
            if let b = best {
                let other = agenda[b]
                if entry.time < other.time || (entry.time == other.time && entry.order < other.order) { best = index }
            } else {
                best = index
            }
        }
        return best
    }

    /// Runs every entry at or before now, then wakes for the earliest entry left.
    private func pump() {
        while let index = earliestIndex(), agenda[index].time <= timeLine.now {
            let entry = agenda.remove(at: index)
            perform(entry.action)
        }
        if let index = earliestIndex() {
            timeLine.wake(at: agenda[index].time) { [weak self] in self?.pump() }
        } else {
            timeLine.cancelWake()
        }
    }

    // MARK: Fetch

    private func beatsPerBar(_ timeBase: TimeBase) -> Int {
        if case .metered(_, let beats, _, _) = timeBase { return beats }
        return 1
    }

    private func audibleClick(_ timeBase: TimeBase) -> Bool {
        route.headphones && timeBase.options.bool("audibleClick", TimeBase.meteredOptions)
    }

    /// Plays a click. A click that starts in the past keeps its later cues, from the first one that is not in the past.
    private func playClick(start: Double, cues: [Cue]) {
        guard !cues.isEmpty else { return }
        let now = timeLine.now
        if start >= now {
            output.play(.click(startTime: start, cues: cues))
            return
        }
        let kept = cues.filter { start + $0.timeMs / 1000 >= now }
        guard let first = kept.first else { return }
        output.play(.click(startTime: start + first.timeMs / 1000,
                           cues: kept.map { Cue(timeMs: $0.timeMs - first.timeMs, kind: $0.kind) }))
    }

    private func placeRest(start: Double, seconds: Double, timeBase: TimeBase) {
        let end = start + seconds
        let cues = Transport.attemptCues(seconds: seconds, timeBase: timeBase, clip: nil)
        let run = ClickRun(startTime: start, cues: cues, beatsPerBar: beatsPerBar(timeBase))
        schedule(at: start) { [unowned self] in
            state.phase = .rest(start: start, end: end)
            state.click = run
        }
        if audibleClick(timeBase) { playClick(start: start, cues: cues) }
    }

    private func fetch() {
        if runner.status == .paused { return }
        var before: [Segment] = []
        var attempt: AttemptPlan?
        loop: while true {
            switch runner.next() {
            case .attempt(let plan):
                attempt = plan
                break loop
            case .finished:
                break loop
            case .skipped:
                continue
            case let segment:
                before.append(segment)
            }
        }
        let now = timeLine.now
        let floor = now + lead
        guard let plan = attempt else {
            for segment in before { place(segment, following: nil) }
            finishRun()
            return
        }

        var restSeconds = 0.0
        var hasCountIn = false
        for segment in before {
            switch segment {
            case .countIn: hasCountIn = true
            case .rest(let seconds, _): restSeconds = seconds
            default: break
            }
        }

        var gapPlaced = false
        if scoringMetered, !hasCountIn, case .metered = plan.timeBase {
            let bar = Transport.barSeconds(plan.timeBase)
            if bar > 0 {
                let required = max(restSeconds, defaults.gradeDelayMs / 1000 + defaults.scheduleLeadMs / 1000)
                let bars = max(1, Int((required / bar - 1e-9).rounded(.up)))
                var seconds = Double(bars) * bar
                if cursor + seconds < floor { seconds = floor - cursor }
                placeRest(start: cursor, seconds: seconds, timeBase: plan.timeBase)
                cursor += seconds
                gapPlaced = true
            }
        }
        for segment in before {
            if gapPlaced, case .rest = segment { continue }
            place(segment, following: plan)
        }
        placeAttempt(plan)
    }

    /// Places a count-in or a rest.
    private func place(_ segment: Segment, following plan: AttemptPlan?) {
        let floor = timeLine.now + lead
        switch segment {
        case .countIn(let seconds, let timeBase):
            let start = max(cursor, floor)
            let end = start + seconds
            let cues = Transport.countInCues(timeBase)
            let run = ClickRun(startTime: start, cues: cues, beatsPerBar: beatsPerBar(timeBase))
            schedule(at: start) { [unowned self] in
                state.phase = .countIn(start: start, end: end)
                state.click = run
                if let plan = plan { state.plan = plan }
            }
            if !cues.isEmpty { output.play(.click(startTime: start, cues: cues)) }
            cursor = end
        case .rest(let seconds, let timeBase):
            guard seconds > 0 else { return }
            let start = max(cursor, floor)
            placeRest(start: start, seconds: seconds, timeBase: timeBase)
            cursor = start + seconds
        default:
            break
        }
    }

    private func progress(for plan: AttemptPlan, windowStart: Double) -> VisitProgress? {
        guard plan.slotIndex < motifs.count else { return nil }
        let condition = motifs[plan.slotIndex].endCondition
        if let key = visitKey, key.slot == plan.slotIndex, key.lap == plan.routineLap {
            // the same visit
        } else {
            visitKey = (plan.slotIndex, plan.routineLap)
            visitStart = windowStart
            extraLaps = 0
            extraSeconds = 0
        }
        if condition.isTimeBased {
            let seconds = condition.settings.number("seconds", Duration.descriptors)
            return .time(startedAt: visitStart, limitSeconds: seconds + extraSeconds)
        }
        let laps = condition.settings.integer("laps", LapCount.descriptors)
        return .laps(current: plan.motifLap, total: laps + extraLaps)
    }

    private func placeAttempt(_ plan: AttemptPlan) {
        let segmentStart = max(cursor, timeLine.now + lead)
        let windowStart = segmentStart + plan.promptSeconds
        let windowEnd = windowStart + plan.listenSeconds
        let motif = motifs[plan.slotIndex]
        let placed = progress(for: plan, windowStart: windowStart)
        let baseLaps = extraLaps, baseSeconds = extraSeconds
        /// The progress when the entry fires, with the extras that "more" added since the placement.
        func shownNow() -> VisitProgress? {
            guard let key = visitKey, key.slot == plan.slotIndex, key.lap == plan.routineLap else { return placed }
            switch placed {
            case .laps(let current, let total)?: return .laps(current: current, total: total + extraLaps - baseLaps)
            case .time(let startedAt, let limit)?: return .time(startedAt: startedAt, limitSeconds: limit + extraSeconds - baseSeconds)
            case nil: return nil
            }
        }

        var clipTarget: ClipTarget?
        if case .clip(let clip) = plan.target { clipTarget = clip }
        let cues = Transport.attemptCues(seconds: plan.listenSeconds, timeBase: plan.timeBase, clip: clipTarget)
        let run = ClickRun(startTime: windowStart, cues: cues, beatsPerBar: beatsPerBar(plan.timeBase))

        if plan.promptSeconds > 0 {
            schedule(at: segmentStart) { [unowned self] in
                state.phase = .prompt(start: segmentStart, end: windowStart)
                state.plan = plan
                state.progress = shownNow()
            }
            schedule(at: windowStart) { [unowned self] in
                state.phase = .window(start: windowStart, end: windowEnd)
                state.click = run
            }
        } else {
            schedule(at: segmentStart) { [unowned self] in
                state.phase = .window(start: windowStart, end: windowEnd)
                state.plan = plan
                state.progress = shownNow()
                state.click = run
            }
        }

        let tones = PromptSounds.tones(plan: plan, prompt: motif.prompt, settings: settings, defaults: defaults)
        if !tones.isEmpty { output.play(.tones(startTime: segmentStart, tones: tones)) }
        if let clip = clipTarget, plan.passKind == .audible {
            output.play(.clip(clip, startTime: windowStart, speed: plan.value))
        }
        if audibleClick(plan.timeBase), !cues.isEmpty { output.play(.click(startTime: windowStart, cues: cues)) }

        cursor = windowEnd
        let reportAt: Double
        if motif.evaluator.earnsPoints {
            reportAt = windowEnd + defaults.gradeDelayMs / 1000
        } else {
            reportAt = max(windowStart, windowEnd - defaults.leadMs / 1000)
        }
        let reportOrder = schedule(at: max(reportAt, timeLine.now)) { [unowned self] in
            report(plan, windowStart: windowStart, windowEnd: windowEnd)
        }
        current = Current(plan: plan, windowStart: windowStart, windowEnd: windowEnd, reportOrder: reportOrder)
    }

    private func reportTime(_ motif: PracticeModel.Motif, windowStart: Double, windowEnd: Double) -> Double {
        if motif.evaluator.earnsPoints { return windowEnd + defaults.gradeDelayMs / 1000 }
        return max(windowStart, windowEnd - defaults.leadMs / 1000)
    }

    // MARK: Report

    private func heardNotes(_ plan: AttemptPlan, windowStart: Double, to end: Double) -> [PlayedNote] {
        var heard = notes.notes(fromTime: windowStart - settings.earlyListenMs / 1000, toTime: end, zeroTime: windowStart)
        if plan.promptSeconds > 0, !route.headphones {
            heard = heard.filter { $0.onsetMs >= settings.guardMs }
        }
        return heard
    }

    private func report(_ plan: AttemptPlan, windowStart: Double, windowEnd: Double) {
        current = nil
        let motif = motifs[plan.slotIndex]
        let now = timeLine.now
        let provides = motif.response.provides
        var performance: Performance = .none
        var responseTimeMs: Double?
        if provides.contains(.notesPerformance) {
            if plan.micOpen {
                performance = .notes(heardNotes(plan, windowStart: windowStart, to: min(windowEnd, now)))
            } else {
                performance = .notes([])
            }
        } else if provides.contains(.choicePerformance), let tap = tappedChoice {
            performance = .choice(tap.label)
            responseTimeMs = tap.responseTimeMs
        }
        tappedChoice = nil
        runner.finishAttempt(performance, responseTimeMs: responseTimeMs)
        var result: AttemptResult?
        if let last = runner.attempts.last, last.plan == plan { result = last.result }
        state.feedback = AttemptFeedback(plan: plan, result: result, selfGrade: nil)
        state.selfGradeOpen = motif.evaluator.usesSelfGrade
        if case .metered = motif.timeBase { scoringMetered = motif.evaluator.earnsPoints } else { scoringMetered = false }
        cursor = windowEnd
        fetch()
    }

    // MARK: Finish

    private func finishRun() {
        if state.selfGradeOpen {
            let until = timeLine.now + defaults.finalGradeSeconds
            state.phase = .finalGrade(until: until)
            schedule(at: until) { [unowned self] in finish() }
        } else {
            finish()
        }
    }

    private func finish() {
        guard !finished else { return }
        finished = true
        let summary = runner.summary()
        state.summary = summary
        state.phase = .finished
        state.selfGradeOpen = false
        onFinish?(summary)
    }

    // MARK: Controls

    /// The attempt whose window is open at `now`, if it has not been reported.
    private func openWindow() -> (current: Current, end: Double)? {
        guard let c = current, case .window(let start, let end) = state.phase, start == c.windowStart,
              start <= timeLine.now, timeLine.now <= end else { return nil }
        return (c, end)
    }

    /// Ends the window now and moves the report.
    private func endWindowNow(_ c: Current) {
        let now = timeLine.now
        agenda.removeAll { $0.order == c.reportOrder }
        let plan = c.plan, windowStart = c.windowStart
        let motif = motifs[plan.slotIndex]
        let reportOrder = schedule(at: max(reportTime(motif, windowStart: windowStart, windowEnd: now), now)) { [unowned self] in
            report(plan, windowStart: windowStart, windowEnd: now)
        }
        current = Current(plan: plan, windowStart: windowStart, windowEnd: now, reportOrder: reportOrder, ended: true)
        state.phase = .window(start: windowStart, end: now)
    }

    public func tap(_ label: String) {
        guard let open = openWindow(), !open.current.ended, !open.current.plan.buttons.isEmpty,
              tappedChoice == nil else { return }
        perform {
            tappedChoice = (label, (timeLine.now - open.current.windowStart) * 1000)
            endWindowNow(open.current)
        }
        pump()
    }

    private func noteArrived() {
        guard let open = openWindow(), !open.current.ended else { return }
        let c = open.current
        let plan = c.plan
        let motif = motifs[plan.slotIndex]
        guard case .free(_, _, let strict) = plan.timeBase, plan.micOpen,
              motif.response.provides.contains(.notesPerformance) else { return }
        let heard = heardNotes(plan, windowStart: c.windowStart, to: timeLine.now)
        var ends = false
        if strict {
            ends = !heard.isEmpty
        } else if !heard.isEmpty {
            let context = GradeContext(timeBase: plan.timeBase, instrument: instrument, selfGrade: nil)
            ends = motif.evaluator.grade(.notes(heard), target: plan.gradedTarget, context: context).verdict == .pass
        }
        guard ends else { return }
        perform { endWindowNow(c) }
        pump()
    }

    public func selfGrade(_ verdict: Verdict) {
        guard state.selfGradeOpen, let feedback = state.feedback else { return }
        runner.selfGrade(verdict)
        perform {
            state.feedback = AttemptFeedback(plan: feedback.plan, result: feedback.result, selfGrade: verdict)
        }
    }

    public func more() {
        guard runner.status == .running, let key = visitKey, let shown = state.plan,
              key.slot == shown.slotIndex, key.lap == shown.routineLap else { return }
        runner.more()
        perform {
            if motifs[shown.slotIndex].endCondition.isTimeBased {
                extraSeconds += settings.moreSeconds
            } else {
                extraLaps += settings.moreLaps
            }
            switch state.progress {
            case .laps(let current, let total)?:
                state.progress = .laps(current: current, total: total + settings.moreLaps)
            case .time(let startedAt, let limit)?:
                state.progress = .time(startedAt: startedAt, limitSeconds: limit + settings.moreSeconds)
            case nil:
                break
            }
        }
    }

    public func pause() {
        switch state.phase {
        case .countIn, .prompt, .window, .rest: break
        default: return
        }
        output.stopAll()
        timeLine.cancelWake()
        agenda.removeAll()
        tappedChoice = nil
        scoringMetered = false
        current = nil
        runner.pause()
        perform {
            state.selfGradeOpen = false
            state.phase = .paused
        }
    }

    public func resume() {
        guard state.phase == .paused, runner.status == .paused else { return }
        perform {
            if runner.resume() {
                cursor = timeLine.now + lead
                fetch()
            } else {
                finish()
            }
        }
        pump()
    }

    public func quit() {
        switch state.phase {
        case .ready, .finished: return
        default: break
        }
        output.stopAll()
        timeLine.cancelWake()
        agenda.removeAll()
        current = nil
        runner.quit()
        perform { finish() }
    }
}
