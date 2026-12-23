import Foundation
import DetectorAdapter
import PracticeModel
import PracticeSession

/// The note source over a DetectorAdapter. The adapter is used only on host.micQueue.
final class MicFeed: NoteSource {
    var onNote: (() -> Void)?

    private let host: AudioEngineHost
    private let adapter: DetectorAdapter

    init(host: AudioEngineHost) {
        self.host = host
        // The default calibration is uncalibrated; this target does not import DetectorKit.
        self.adapter = DetectorAdapter(sampleRate: host.inputSampleRate)
        host.onMicBlock = { [weak self] block in
            guard let self = self else { return }
            let gotNote = self.adapter.process(block.samples, firstSampleTime: block.firstSampleTime)
            if gotNote {
                DispatchQueue.main.async { [weak self] in self?.onNote?() }
            }
        }
    }

    func notes(fromTime: Double, toTime: Double, zeroTime: Double) -> [PlayedNote] {
        host.micQueue.sync {
            adapter.notes(fromTime: fromTime, toTime: toTime, zeroTime: zeroTime)
        }
    }
}
