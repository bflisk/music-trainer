import Foundation

public struct StringCapture: Equatable, Sendable {
    public var stringIndex: Int          // 0 = low E
    public var expected: Note
    public var detected: Note
    public var centsFromExpected: Double // 1200 * log2(f / expected frequency)
    public var levelDb: Double
    public var algorithmTimeMs: Double
    public var onsetSample: Int

    public init(stringIndex: Int, expected: Note, detected: Note, centsFromExpected: Double,
                levelDb: Double, algorithmTimeMs: Double, onsetSample: Int) {
        self.stringIndex = stringIndex
        self.expected = expected
        self.detected = detected
        self.centsFromExpected = centsFromExpected
        self.levelDb = levelDb
        self.algorithmTimeMs = algorithmTimeMs
        self.onsetSample = onsetSample
    }
}

public enum CalibrationUpdate: Equatable, Sendable {
    case noiseFloorMeasured(Double)
    case stringCaptured(StringCapture)
    case finished(Calibration)
}

public final class CalibrationSession {
    public static let openStrings: [Note] = [40, 45, 50, 55, 59, 64].map { Note(midi: $0) }

    private let sampleRate: Double
    private let parameters: Parameters
    private let fast: FastPitchDetector
    private let silenceCount: Int
    private let levelWindowSamples: Int

    private var pending: [Float] = []
    private var totalSamples = 0          // samples that the session has consumed
    private var inSilencePhase = true
    private var isFinished = false
    private var silenceSamples: [Float] = []
    private var noiseFloorDb = 0.0
    private var onsetDetector: OnsetDetector
    private var tail: [Float]

    private var stringIndex = 0
    private var captures: [StringCapture] = []
    private var levels: [Double] = []

    // State of the string that the session is measuring now.
    private var isMeasuring = false
    private var onsetSample = 0
    private var levelWindowEnd = 0
    private var highestLevelDb = -120.0
    private var runNote: Note? = nil
    private var runFrequencies: [Double] = []
    private var hasStablePitch = false
    private var stableNote = Note(midi: 0)
    private var stableCents = 0.0
    private var stableEndSample = 0

    public init(sampleRate: Double, parameters: Parameters) {
        self.sampleRate = sampleRate
        self.parameters = parameters
        self.fast = FastPitchDetector(parameters: parameters)
        self.silenceCount = max(0, Int((parameters.silenceSeconds * sampleRate).rounded()))
        self.levelWindowSamples = max(0, Int((parameters.stringLevelWindowMs * sampleRate / 1000.0).rounded()))
        self.onsetDetector = OnsetDetector(sampleRate: sampleRate,
                                           noiseFloorDb: parameters.defaultNoiseFloorDb,
                                           parameters: parameters)
        self.tail = [Float](repeating: 0, count: parameters.fastWindowLong)
    }

    /// nil in the silence phase and after the end.
    public var currentStringIndex: Int? {
        if inSilencePhase || isFinished { return nil }
        return stringIndex
    }

    public func process(_ samples: [Float]) -> [CalibrationUpdate] {
        var updates: [CalibrationUpdate] = []
        if isFinished { return updates }
        pending.append(contentsOf: samples)
        var consumed = 0

        if inSilencePhase {
            let need = silenceCount - silenceSamples.count
            let take = min(need, pending.count - consumed)
            if take > 0 {
                silenceSamples.append(contentsOf: pending[consumed..<(consumed + take)])
                consumed += take
                totalSamples += take
            }
            if silenceSamples.count >= silenceCount {
                noiseFloorDb = max(parameters.minNoiseFloorDb, DSP.rmsDb(silenceSamples))
                silenceSamples = []
                onsetDetector = OnsetDetector(sampleRate: sampleRate, noiseFloorDb: noiseFloorDb,
                                              parameters: parameters)
                inSilencePhase = false
                updates.append(.noiseFloorMeasured(noiseFloorDb))
            }
        }

        if !inSilencePhase {
            let hopSize = parameters.hopSize
            while !isFinished && pending.count - consumed >= hopSize {
                let hop = Array(pending[consumed..<(consumed + hopSize)])
                consumed += hopSize
                handle(hop: hop, hopStartSample: totalSamples, updates: &updates)
                totalSamples += hopSize
            }
        }

        if isFinished {
            pending = []
        } else if consumed > 0 {
            pending.removeFirst(consumed)
        }
        return updates
    }

    private func handle(hop: [Float], hopStartSample: Int, updates: inout [CalibrationUpdate]) {
        tail.append(contentsOf: hop)
        if tail.count > parameters.fastWindowLong {
            tail.removeFirst(tail.count - parameters.fastWindowLong)
        }

        // The onset detector sees every hop, so that its history stays complete.
        let onset = onsetDetector.process(hop: hop, hopStartSample: hopStartSample)
        let levelDb = onsetDetector.currentLevelDb
        let hopEnd = hopStartSample + hop.count

        // A new onset starts a measurement. It also restarts a measurement that has no stable pitch yet.
        // After the stable pitch exists, the session only waits for the level window and ignores onsets.
        if let onsetAt = onset, !isMeasuring || !hasStablePitch {
            isMeasuring = true
            onsetSample = onsetAt
            levelWindowEnd = onsetAt + levelWindowSamples
            highestLevelDb = levelDb
            runNote = nil
            runFrequencies = []
            hasStablePitch = false
        }
        if !isMeasuring { return }

        if hopStartSample < levelWindowEnd {
            highestLevelDb = max(highestLevelDb, levelDb)
        }

        // The pitch window must hold only samples from the start of the onset hop on.
        // Before that, it holds the sound of the last string.
        let windowIsNew = hopEnd - onsetSample >= parameters.fastWindowLong
        if !hasStablePitch && windowIsNew {
            if let hz = fast.estimate(tail: tail, sampleRate: sampleRate) {
                let note = Note.nearest(toFrequency: hz).note
                if let current = runNote, current == note {
                    runFrequencies.append(hz)
                } else {
                    runNote = note
                    runFrequencies = [hz]
                }
                if runFrequencies.count >= parameters.stableFrameCount {
                    var sum = 0.0
                    for f in runFrequencies { sum += f }
                    let meanHz = sum / Double(runFrequencies.count)
                    let expected = CalibrationSession.openStrings[stringIndex]
                    hasStablePitch = true
                    stableNote = note
                    stableCents = 1200.0 * log2(meanHz / expected.frequency())
                    stableEndSample = hopEnd
                }
            } else {
                runNote = nil
                runFrequencies = []
            }
        }

        if hasStablePitch && hopEnd >= levelWindowEnd {
            emitCapture(updates: &updates)
        }
    }

    private func emitCapture(updates: inout [CalibrationUpdate]) {
        let expected = CalibrationSession.openStrings[stringIndex]
        let capture = StringCapture(
            stringIndex: stringIndex,
            expected: expected,
            detected: stableNote,
            centsFromExpected: stableCents,
            levelDb: highestLevelDb,
            algorithmTimeMs: Double(stableEndSample - onsetSample) * 1000.0 / sampleRate,
            onsetSample: onsetSample)
        captures.append(capture)
        levels.append(highestLevelDb)
        updates.append(.stringCaptured(capture))
        isMeasuring = false
        stringIndex += 1

        if stringIndex >= CalibrationSession.openStrings.count {
            isFinished = true
            let calibration = Calibration(
                tuningOffsetCents: tuningOffset(),
                noiseFloorDb: noiseFloorDb,
                stringLevelsDb: levels)
            updates.append(.finished(calibration))
        }
    }

    /// The median of the cents values that are within calibrationMaxOffsetCents. 0 if there is none.
    private func tuningOffset() -> Double {
        var values: [Double] = []
        for capture in captures where abs(capture.centsFromExpected) <= parameters.calibrationMaxOffsetCents {
            values.append(capture.centsFromExpected)
        }
        if values.isEmpty { return 0 }
        values.sort()
        let middle = values.count / 2
        if values.count % 2 == 1 {
            return values[middle]
        }
        return (values[middle - 1] + values[middle]) / 2.0
    }
}
