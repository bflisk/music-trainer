import AVFoundation
import PracticeEngine

/// Reads the current audio session route on each access.
struct LiveAudioRoute: AudioRoute {
    private var outputTypes: [AVAudioSession.Port] {
        AVAudioSession.sharedInstance().currentRoute.outputs.map { $0.portType }
    }

    var headphones: Bool {
        let wanted: Set<AVAudioSession.Port> = [.headphones, .bluetoothA2DP, .bluetoothHFP, .bluetoothLE, .usbAudio]
        return outputTypes.contains { wanted.contains($0) }
    }

    var bluetooth: Bool {
        let wanted: Set<AVAudioSession.Port> = [.bluetoothA2DP, .bluetoothHFP, .bluetoothLE]
        return outputTypes.contains { wanted.contains($0) }
    }
}
