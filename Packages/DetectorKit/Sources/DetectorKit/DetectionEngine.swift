import Foundation

/// The event state machine. It cuts the mic samples into hops, runs the onset detector and
/// both pitch detectors once per hop, and emits the updates of each event.
/// One thread uses the engine. It has no locks.
public final class DetectionEngine {
    private let sampleRate: Double
    private let parameters: Parameters
    private let calibration: Calibration
    private let hopSize: Int
    private let stableCount: Int
    private let slowInterval: Int
    private let dashHoldHops: Int
    private let historyLength: Int

    private var onsetDetector: OnsetDetector
    private let fastDetector: FastPitchDetector
    private let slowDetector: SlowPitchDetector

    /// Samples that do not fill a hop yet. NaN and infinite samples are already 0.
    private var pending: [Float] = []
    /// The newest samples, newest last. The count is from historyLength to 2 * historyLength - 1.
    private var history: [Float]

    private var nextId = 0
    private var active: DetectionEvent? = nil
    /// Hops of the active event on which the slow path could run (slowMinWindow reached).
    private var slowReadyHops = 0
    private var quietHops = 0

    private var fastRunNote: Note? = nil
    private var fastRunCents: [Double] = []
    private var slowRunNotes: [Note]? = nil
    private var slowRunCount = 0

    /// The count of samples in complete hops.
    public private(set) var samplesProcessed: Int = 0

    public var currentLevelDb: Double {
        return onsetDetector.currentLevelDb
    }

    public init(sampleRate: Double, parameters: Parameters, calibration: Calibration) {
        self.sampleRate = sampleRate
        self.parameters = parameters
        self.calibration = calibration
        self.hopSize = max(1, parameters.hopSize)
        self.stableCount = max(1, parameters.stableFrameCount)
        self.slowInterval = max(1, parameters.slowHopInterval)
        self.dashHoldHops = max(1, parameters.dashHoldHops)
        self.historyLength = max(parameters.slowWindow, parameters.fastWindowLong)
        self.onsetDetector = OnsetDetector(sampleRate: sampleRate,
                                           noiseFloorDb: calibration.noiseFloorDb,
                                           parameters: parameters)
        self.fastDetector = FastPitchDetector(parameters: parameters)
        self.slowDetector = SlowPitchDetector(parameters: parameters)
        self.history = [Float](repeating: 0, count: max(parameters.slowWindow,
                                                        parameters.fastWindowLong))
    }

    /// Accepts any number of samples. Cuts them into hops internally.
    public func process(_ samples: [Float]) -> [EngineUpdate] {
        var updates: [EngineUpdate] = []
        pending.reserveCapacity(pending.count + samples.count)
        for s in samples {
            pending.append(s.isFinite ? s : 0)
        }
        var start = 0
        while pending.count - start >= hopSize {
            let hop = Array(pending[start..<(start + hopSize)])
            start += hopSize
            processHop(hop, into: &updates)
        }
        if start > 0 {
            pending.removeFirst(start)
        }
        return updates
    }

    // MARK: - One hop

    private func processHop(_ hop: [Float], into updates: inout [EngineUpdate]) {
        let hopStart = samplesProcessed
        let hopEnd = hopStart + hop.count
        appendToHistory(hop)
        samplesProcessed = hopEnd

        // Step 1 and 2: the onset.
        let onset = onsetDetector.process(hop: hop, hopStartSample: hopStart)
        let level = onsetDetector.currentLevelDb
        if let onsetSample = onset {
            if let current = active {
                let elapsedMs = Double(onsetSample - current.onsetSample) * 1000.0 / sampleRate
                if elapsedMs >= parameters.onsetGroupWindowMs {
                    endActive(endSample: onsetSample, into: &updates)
                    startEvent(onsetSample: onsetSample)
                }
            } else {
                startEvent(onsetSample: onsetSample)
            }
        }

        guard var event = active else { return }
        let hadPath = event.fast != nil || event.slow != nil
        var changed = false

        // Step 3: the fast path.
        if hopEnd > event.onsetSample {
            if runFastPath(&event, hopEnd: hopEnd) {
                changed = true
            }
        }

        // Step 4: the slow path. It waits for slowMinWindow post-onset samples. A hop before
        // that is not an empty result. Then it runs every slowInterval hops, counted from the
        // first hop where it can run.
        if hopEnd - event.onsetSample >= max(1, parameters.slowMinWindow) {
            if slowReadyHops % slowInterval == 0 {
                if runSlowPath(&event, hopEnd: hopEnd) {
                    changed = true
                }
            }
            slowReadyHops += 1
        }
        active = event

        // Step 5: one update for the hop.
        if changed {
            if hadPath {
                updates.append(.updated(event))
            } else {
                updates.append(.started(event))
            }
        }

        // Step 6: the dash.
        if level < calibration.noiseFloorDb + parameters.dashMarginDb {
            quietHops += 1
        } else {
            quietHops = 0
        }
        if quietHops >= dashHoldHops {
            endActive(endSample: hopEnd, into: &updates)
        }
    }

    // MARK: - Events

    private func startEvent(onsetSample: Int) {
        active = DetectionEvent(id: nextId, onsetSample: onsetSample)
        nextId += 1
        slowReadyHops = 0
        quietHops = 0
        fastRunNote = nil
        fastRunCents = []
        slowRunNotes = nil
        slowRunCount = 0
    }

    /// Step 7. An event with a path gets its end and hold time and emits .ended.
    /// An event with no path is discarded with no update.
    private func endActive(endSample: Int, into updates: inout [EngineUpdate]) {
        guard var event = active else { return }
        active = nil
        var earliest: Int? = nil
        if let f = event.fast {
            earliest = f.decisionSample
        }
        if let s = event.slow {
            if let e = earliest {
                earliest = min(e, s.decisionSample)
            } else {
                earliest = s.decisionSample
            }
        }
        guard let decision = earliest else { return }
        event.endSample = endSample
        event.holdTimeMs = Double(endSample - decision) / sampleRate * 1000.0
        updates.append(.ended(event))
    }

    // MARK: - Paths

    /// Returns true if the fast path of the event changed.
    private func runFastPath(_ event: inout DetectionEvent, hopEnd: Int) -> Bool {
        // Use only the samples after the onset, at most fastWindowLong of them.
        let available = min(hopEnd - event.onsetSample, parameters.fastWindowLong)
        // Too few samples: no estimate on this hop. The run count is 0 here.
        if available < parameters.fastMinWindow || available <= 0 { return false }
        guard let hz = estimateFast(window: historyTail(available)) else {
            fastRunNote = nil
            fastRunCents = []
            return false
        }
        // FastPitchDetector returns only finite frequencies in minFrequencyHz...maxFrequencyHz.
        let nearest = Note.nearest(toFrequency: hz, offsetCents: calibration.tuningOffsetCents)
        if let runNote = fastRunNote, runNote == nearest.note {
            fastRunCents.append(nearest.cents)
        } else {
            fastRunNote = nearest.note
            fastRunCents = [nearest.cents]
        }
        // Act only on the hop where the run reaches the stable count.
        guard fastRunCents.count == stableCount else { return false }

        var sum = 0.0
        for c in fastRunCents {
            sum += c
        }
        let mean = sum / Double(fastRunCents.count)
        let detection = Naming.describe([nearest.note], centsOffset: mean)

        if let current = event.fast {
            if current.detection.notes == detection.notes { return false }
            event.fast = PathResult(detection: detection,
                                    decisionSample: current.decisionSample,
                                    algorithmTimeMs: current.algorithmTimeMs,
                                    correctionCount: current.correctionCount + 1)
            return true
        }
        event.fast = PathResult(detection: detection,
                                decisionSample: hopEnd,
                                algorithmTimeMs: algorithmTimeMs(event: event, decisionSample: hopEnd),
                                correctionCount: 0)
        return true
    }

    /// Short window first. If it gives nil or a pitch less than fastLongBelowHz, use all of `window`.
    private func estimateFast(window: [Float]) -> Double? {
        let shortCount = parameters.fastWindowShort
        if shortCount > 0 && window.count >= shortCount {
            let short = Array(window[(window.count - shortCount)..<window.count])
            if let hz = fastDetector.estimate(window: short, sampleRate: sampleRate),
               hz >= parameters.fastLongBelowHz {
                return hz
            }
        }
        return fastDetector.estimate(window: window, sampleRate: sampleRate)
    }

    /// Returns true if the slow path of the event changed.
    private func runSlowPath(_ event: inout DetectionEvent, hopEnd: Int) -> Bool {
        let window = historyTail(parameters.slowWindow)
        let notes = slowDetector.detect(window: window, sampleRate: sampleRate,
                                        offsetCents: calibration.tuningOffsetCents)
        if notes.isEmpty {
            slowRunNotes = nil
            slowRunCount = 0
            return false
        }
        if let runNotes = slowRunNotes, runNotes == notes {
            slowRunCount += 1
        } else {
            slowRunNotes = notes
            slowRunCount = 1
        }
        // Act only on the run where the count reaches the stable count.
        guard slowRunCount == stableCount else { return false }

        let detection = Naming.describe(notes, centsOffset: nil)

        if let current = event.slow {
            if current.detection.notes == detection.notes { return false }
            event.slow = PathResult(detection: detection,
                                    decisionSample: current.decisionSample,
                                    algorithmTimeMs: current.algorithmTimeMs,
                                    correctionCount: current.correctionCount + 1)
            return true
        }
        event.slow = PathResult(detection: detection,
                                decisionSample: hopEnd,
                                algorithmTimeMs: algorithmTimeMs(event: event, decisionSample: hopEnd),
                                correctionCount: 0)
        return true
    }

    private func algorithmTimeMs(event: DetectionEvent, decisionSample: Int) -> Double {
        return Double(decisionSample - event.onsetSample) / sampleRate * 1000.0
    }

    // MARK: - History

    private func appendToHistory(_ hop: [Float]) {
        history.append(contentsOf: hop)
        // Trim in blocks. The cost is O(historyLength) once per historyLength samples.
        if history.count >= 2 * historyLength {
            history.removeFirst(history.count - historyLength)
        }
    }

    /// The newest `count` samples, newest last. Missing samples count as 0.
    private func historyTail(_ count: Int) -> [Float] {
        if count <= 0 { return [] }
        if count > history.count {
            return [Float](repeating: 0, count: count - history.count) + history
        }
        return Array(history[(history.count - count)..<history.count])
    }
}
