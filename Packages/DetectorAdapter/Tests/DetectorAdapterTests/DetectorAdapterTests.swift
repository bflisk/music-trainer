import XCTest
import DetectorKit
import MusicCore
import PracticeModel
@testable import DetectorAdapter

private func path(_ midis: [Int], cents: Double? = nil) -> PathResult {
    PathResult(detection: Detection(notes: midis.map { Note(midi: $0) }, kind: midis.count == 1 ? .note : .chord,
                                    name: "", centsOffset: cents),
               decisionSample: 0, algorithmTimeMs: 0, correctionCount: 0)
}

private func event(_ id: Int, onset: Int, midis: [Int]? = nil, end: Int? = nil) -> DetectionEvent {
    DetectionEvent(id: id, onsetSample: onset, fast: midis.map { path($0) }, endSample: end)
}

private let rate = 1000.0

private func block(_ n: Int = 1000) -> [Float] { [Float](repeating: 0, count: n) }

/// An adapter whose `process` returns the queued update lists, one per call.
private func scripted(_ queue: [[EngineUpdate]], retention: Double = 60) -> DetectorAdapter {
    var q = queue
    return DetectorAdapter(sampleRate: rate, process: { _ in q.isEmpty ? [] : q.removeFirst() },
                           retentionSeconds: retention)
}

final class DetectorAdapterTests: XCTestCase {
    func testOnsetAndEndFollowTheSampleClock() {
        let a = scripted([[.started(event(1, onset: 500, midis: [57]))],
                          [.ended(event(1, onset: 500, midis: [57], end: 800))]])
        a.process(block(), firstSampleTime: 10)
        a.process(block(), firstSampleTime: 11)
        let notes = a.notes(fromTime: 10, toTime: 11, zeroTime: 10.2)
        XCTAssertEqual(notes.count, 1)
        XCTAssertEqual(notes[0].pitch, Pitch(midi: 57))
        XCTAssertEqual(notes[0].centsError, 0)
        XCTAssertEqual(notes[0].onsetMs, 300, accuracy: 1e-6)
        XCTAssertEqual(notes[0].endMs!, 600, accuracy: 1e-6)
    }

    func testAnOpenEventHasNoEnd() {
        let a = scripted([[.started(event(1, onset: 500, midis: [57]))]])
        a.process(block(), firstSampleTime: 10)
        let notes = a.notes(fromTime: 10, toTime: 11, zeroTime: 10)
        XCTAssertEqual(notes.count, 1)
        XCTAssertNil(notes[0].endMs)
    }

    func testTheWindowQueryKeepsTheClosedRangeOnly() {
        // Onsets at 10.1, 10.2, 10.5, 10.8, 10.9, started out of order.
        let a = scripted([[.started(event(1, onset: 500, midis: [60])),
                           .started(event(2, onset: 100, midis: [61])),
                           .started(event(3, onset: 900, midis: [62])),
                           .started(event(4, onset: 200, midis: [63])),
                           .started(event(5, onset: 800, midis: [64]))]])
        a.process(block(), firstSampleTime: 10)
        let notes = a.notes(fromTime: 10.2, toTime: 10.8, zeroTime: 10)
        XCTAssertEqual(notes.map { $0.pitch.midi }, [63, 60, 64])
    }

    func testEachBlockAnchorsItsOwnSamples() {
        let a = scripted([[], [.started(event(1, onset: 1500, midis: [57]))]])
        a.process(block(), firstSampleTime: 10)
        a.process(block(), firstSampleTime: 11.002)
        let notes = a.notes(fromTime: 11, toTime: 12, zeroTime: 11)
        XCTAssertEqual(notes.count, 1)
        XCTAssertEqual(notes[0].onsetMs, 502, accuracy: 1e-6)
    }

    func testALaterCorrectionDoesNotChangeAnEarlierResult() {
        let a = scripted([[.started(event(1, onset: 500, midis: [57]))],
                          [.updated(event(1, onset: 500, midis: [58]))]])
        a.process(block(), firstSampleTime: 10)
        let first = a.notes(fromTime: 10, toTime: 11, zeroTime: 10)
        a.process(block(), firstSampleTime: 11)
        let second = a.notes(fromTime: 10, toTime: 11, zeroTime: 10)
        XCTAssertEqual(first.map { $0.pitch.midi }, [57])
        XCTAssertEqual(second.map { $0.pitch.midi }, [58])
    }

    func testProcessReportsOnlyANewNote() {
        let chord = DetectionEvent(id: 2, onsetSample: 100, slow: path([45, 52, 57]))
        let a = scripted([[.started(event(1, onset: 100, midis: [57]))],
                          [.updated(event(1, onset: 100, midis: [57], end: 300))],
                          [.started(chord)],
                          [.updated(DetectionEvent(id: 2, onsetSample: 100, fast: path([57])))]])
        XCTAssertTrue(a.process(block(), firstSampleTime: 10))
        XCTAssertFalse(a.process(block(), firstSampleTime: 11))
        XCTAssertFalse(a.process(block(), firstSampleTime: 12))
        XCTAssertTrue(a.process(block(), firstSampleTime: 13))
    }

    func testOldEventsAreDropped() {
        let a = scripted([[.started(event(1, onset: 0, midis: [57]))], []])
        a.process(block(), firstSampleTime: 10)
        a.process(block(), firstSampleTime: 100)
        XCTAssertTrue(a.notes(fromTime: 0, toTime: 200, zeroTime: 0).isEmpty)
    }

    func testARealEngineFindsOnePluckedNote() {
        let rate = 48000.0
        let adapter = DetectorAdapter(sampleRate: rate, calibration: Calibration(tuningOffsetCents: 0, noiseFloorDb: -70,
                                                                                 stringLevelsDb: [0, 0, 0, 0, 0, 0]))
        let signal = AdapterSynth.silence(seconds: 0.5, sampleRate: rate) + AdapterSynth.pluck(midi: 57, seconds: 1.0, sampleRate: rate)
        var start = 0
        while start < signal.count {
            let end = min(signal.count, start + 1024)
            adapter.process(Array(signal[start..<end]), firstSampleTime: 5 + Double(start) / rate)
            start = end
        }
        let notes = adapter.notes(fromTime: 5, toTime: 7, zeroTime: 5)
        XCTAssertEqual(notes.map { $0.pitch.midi }, [57])
        XCTAssertEqual(notes[0].onsetMs, 500, accuracy: 30)
    }
}
