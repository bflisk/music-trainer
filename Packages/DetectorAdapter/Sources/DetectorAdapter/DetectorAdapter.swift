import DetectorKit
import MusicCore
import PracticeModel

public enum AdapterDefaults {
    public static let retentionSeconds: Double = 60
}

/// Wraps one detection engine. One thread uses it.
public final class DetectorAdapter {
    private struct Anchor { let index: Int; let time: Double }
    private struct Record {
        var event: DetectionEvent
        var onsetTime: Double
        var endTime: Double?
        var reported: Bool
    }

    private let sampleRate: Double
    private let retentionSeconds: Double
    private let processBlock: ([Float]) -> [EngineUpdate]
    private var sampleCount = 0
    private var anchors: [Anchor] = []
    private var records: [Int: Record] = [:]

    /// `process` turns samples into engine updates. The tests pass a script.
    public init(sampleRate: Double, process: @escaping ([Float]) -> [EngineUpdate],
                retentionSeconds: Double = AdapterDefaults.retentionSeconds) {
        self.sampleRate = sampleRate
        self.processBlock = process
        self.retentionSeconds = retentionSeconds
    }

    /// Wraps a real `DetectionEngine`.
    public convenience init(sampleRate: Double, parameters: Parameters = Parameters(),
                            calibration: Calibration = .uncalibrated) {
        let engine = DetectionEngine(sampleRate: sampleRate, parameters: parameters, calibration: calibration)
        self.init(sampleRate: sampleRate, process: { engine.process($0) })
    }

    /// `firstSampleTime` is the time line time of `samples[0]`. Returns true if an event got its first one-note detection.
    @discardableResult
    public func process(_ samples: [Float], firstSampleTime: Double) -> Bool {
        anchors.append(Anchor(index: sampleCount, time: firstSampleTime))
        sampleCount += samples.count
        var gotNote = false
        for update in processBlock(samples) {
            let event: DetectionEvent
            switch update {
            case .started(let e), .updated(let e), .ended(let e): event = e
            }
            let onsetTime = time(ofSample: event.onsetSample)
            let endTime = event.endSample.map { time(ofSample: $0) }
            var reported = records[event.id]?.reported ?? false
            if !reported,
               DetectionMapping.playedNote(event, onsetTime: onsetTime, endTime: endTime, zeroTime: 0) != nil {
                reported = true
                gotNote = true
            }
            records[event.id] = Record(event: event, onsetTime: onsetTime, endTime: endTime, reported: reported)
        }
        prune()
        return gotNote
    }

    /// The notes whose onset time is in `fromTime...toTime`, sorted by onset. Times count from `zeroTime`.
    /// An event that has not ended has an `endMs` of nil.
    public func notes(fromTime: Double, toTime: Double, zeroTime: Double) -> [PlayedNote] {
        guard fromTime <= toTime else { return [] }
        return records.values
            .filter { $0.onsetTime >= fromTime && $0.onsetTime <= toTime }
            .sorted { ($0.onsetTime, $0.event.id) < ($1.onsetTime, $1.event.id) }
            .compactMap { DetectionMapping.playedNote($0.event, onsetTime: $0.onsetTime,
                                                      endTime: $0.endTime, zeroTime: zeroTime) }
    }

    private func time(ofSample s: Int) -> Double {
        guard let first = anchors.first else { return 0 }
        var anchor = first
        for a in anchors.reversed() where a.index <= s {
            anchor = a
            break
        }
        return anchor.time + Double(s - anchor.index) / sampleRate
    }

    private func prune() {
        guard let newest = anchors.last else { return }
        let cutoff = newest.time - retentionSeconds
        records = records.filter { $0.value.onsetTime >= cutoff }
        // Keep the newest anchor at or before the cutoff so older samples still map.
        if let keep = anchors.lastIndex(where: { $0.time <= cutoff }), keep > 0 {
            anchors.removeFirst(keep)
        }
    }
}
