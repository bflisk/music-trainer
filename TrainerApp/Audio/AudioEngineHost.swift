import AVFoundation
import Foundation
import PracticeModel
import PracticeEngine
import PracticeSession

enum AudioEngineHostError: Error {
    case noInput
    case notStarted
}

/// A block of mic samples from one audio callback.
struct MicBlock {
    let samples: [Float]
    let firstSampleTime: Double      // the capture host time minus session.inputLatency
}

/// The audio session, the engine, the mic sink, and three players. Call start() and stop() on the main queue.
final class AudioEngineHost: SoundOutput {
    let micQueue = DispatchQueue(label: "AudioEngineHost.mic", qos: .userInteractive)
    var onMicBlock: ((MicBlock) -> Void)?            // called on micQueue
    var onInterruption: (() -> Void)?                // called on the main queue
    private(set) var inputSampleRate: Double = AudioEngineHost.preferredSampleRate

    static let preferredSampleRate: Double = 48000
    static let preferredBufferFrames: Double = 256

    private let clipURL: (MediaRef) -> URL?
    private var engine: AVAudioEngine?
    private let clickPlayer = AVAudioPlayerNode()
    private let tonePlayer = AVAudioPlayerNode()
    private let clipPlayer = AVAudioPlayerNode()
    private let timePitch = AVAudioUnitTimePitch()
    private var outputFormat: AVAudioFormat?
    private var clipFormat: AVAudioFormat?
    private var clipFile: (id: UUID, file: AVAudioFile)?
    private var observerTokens: [NSObjectProtocol] = []

    init(clipURL: @escaping (MediaRef) -> URL?) {
        self.clipURL = clipURL
    }

    deinit {
        removeObservers()
        engine?.stop()
    }

    // MARK: - Start and stop

    func start() throws {
        stop()
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .measurement,
                                options: [.defaultToSpeaker, .allowBluetoothA2DP])
        try session.setPreferredSampleRate(Self.preferredSampleRate)
        try session.setPreferredIOBufferDuration(Self.preferredBufferFrames / Self.preferredSampleRate)
        try session.setActive(true)

        let newEngine = AVAudioEngine()
        do {
            let input = newEngine.inputNode
            let inputFormat = input.outputFormat(forBus: 0)
            // A zero format means no mic or no permission. Connecting with it raises an
            // Objective-C exception that Swift cannot catch, so throw before the connect call.
            guard inputFormat.sampleRate > 0, inputFormat.channelCount > 0 else {
                try? session.setActive(false, options: .notifyOthersOnDeactivation)
            throw AudioEngineHostError.noInput
            }
            inputSampleRate = inputFormat.sampleRate

            let inputLatency = session.inputLatency
                    let sink = AVAudioSinkNode(receiverBlock: { [weak self] (timestamp, frameCount, inputData) -> OSStatus in
                guard let self = self else { return noErr }
                let buffers = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: inputData))
                guard buffers.count > 0 else { return noErr }
                let channel0 = buffers[0]
                guard let data = channel0.mData else { return noErr }
                let bytesFrames = Int(channel0.mDataByteSize) / MemoryLayout<Float>.size
                let frames = min(Int(frameCount), bytesFrames)
                guard frames > 0 else { return noErr }

                // This copy allocates on the audio thread, as in the AudioInput probe.
                let floats = data.assumingMemoryBound(to: Float.self)
                let samples = Array(UnsafeBufferPointer(start: floats, count: frames))
                let captureTime: Double
                if timestamp.pointee.mFlags.contains(.hostTimeValid) {
                    captureTime = HostTime.seconds(forTicks: timestamp.pointee.mHostTime)
                } else {
                    captureTime = HostTime.now()
                }
                let block = MicBlock(samples: samples, firstSampleTime: captureTime - inputLatency)
                self.micQueue.async { [weak self] in
                    self?.onMicBlock?(block)
                }
                return noErr
            })
            newEngine.attach(sink)
            newEngine.connect(input, to: sink, format: inputFormat)

            let mixer = newEngine.mainMixerNode
            let rate = mixer.outputFormat(forBus: 0).sampleRate
            let monoFormat = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: rate > 0 ? rate : Self.preferredSampleRate,
                                           channels: 1, interleaved: false)!
            outputFormat = monoFormat
            clipFormat = monoFormat
            timePitch.pitch = 0
            newEngine.attach(clickPlayer)
            newEngine.attach(tonePlayer)
            newEngine.attach(clipPlayer)
            newEngine.attach(timePitch)
            newEngine.connect(clickPlayer, to: mixer, format: monoFormat)
            newEngine.connect(tonePlayer, to: mixer, format: monoFormat)
            newEngine.connect(clipPlayer, to: timePitch, format: monoFormat)
            newEngine.connect(timePitch, to: mixer, format: monoFormat)

            newEngine.prepare()
            try newEngine.start()
        } catch {
            // Nodes attached to a failed engine cannot attach to the next one.
            newEngine.stop()
            for node in [clickPlayer, tonePlayer, clipPlayer, timePitch] where node.engine != nil {
                newEngine.detach(node)
            }
            try? session.setActive(false, options: .notifyOthersOnDeactivation)
            throw error
        }
        engine = newEngine
        for player in [clickPlayer, tonePlayer, clipPlayer] { player.play() }
        addObservers()
    }

    func stop() {
        removeObservers()
        guard let running = engine else { return }
        for player in [clickPlayer, tonePlayer, clipPlayer] { player.stop() }
        running.stop()
        for node in [clickPlayer, tonePlayer, clipPlayer, timePitch] where node.engine != nil {
            running.detach(node)
        }
        engine = nil
        clipFile = nil
    }

    // MARK: - Sound

    func play(_ request: SoundRequest) {
        guard engine != nil, let format = outputFormat else { return }
        let latency = AVAudioSession.sharedInstance().outputLatency
        func when(_ time: Double) -> AVAudioTime {
            AVAudioTime(hostTime: HostTime.ticks(forSeconds: time - latency))
        }
        switch request {
        case .click(let startTime, let cues):
            let accent = buffer(ClickSound.samples(.accent, sampleRate: format.sampleRate), format: format)
            let normal = buffer(ClickSound.samples(.normal, sampleRate: format.sampleRate), format: format)
            for cue in cues {
                guard let pcm = cue.kind == .accent ? accent : normal else { continue }
                clickPlayer.scheduleBuffer(pcm, at: when(startTime + cue.timeMs / 1000), options: [], completionHandler: nil)
            }
        case .tones(let startTime, let tones):
            let samples = PluckSynth.render(tones, sampleRate: format.sampleRate)
            guard let pcm = buffer(samples, format: format) else { return }
            tonePlayer.scheduleBuffer(pcm, at: when(startTime), options: [], completionHandler: nil)
        case .clip(let target, let startTime, let speed):
            guard let file = openClip(target.media), let running = engine else { return }
            if clipFormat != file.processingFormat {
                // Both links use the file format; the mixer converts to the output rate.
                // Connecting on a running engine is supported; the player is stopped first and restarted.
                clipPlayer.stop()
                running.connect(clipPlayer, to: timePitch, format: file.processingFormat)
                running.connect(timePitch, to: running.mainMixerNode, format: file.processingFormat)
                clipFormat = file.processingFormat
                clipPlayer.play()
            }
            let fileRate = file.processingFormat.sampleRate
            let first = AVAudioFramePosition(max(0, target.start) * fileRate)
            let last = min(AVAudioFramePosition(max(0, target.end) * fileRate), file.length)
            guard last > first else { return }
            timePitch.rate = Float(speed)
            clipPlayer.scheduleSegment(file, startingFrame: first, frameCount: AVAudioFrameCount(last - first),
                                       at: when(startTime), completionHandler: nil)
        }
    }

    /// Stopping a player and playing it again clears everything scheduled on it.
    /// play() raises an uncatchable exception on a stopped engine, so it is only called while running.
    func stopAll() {
        guard let running = engine else { return }
        let isRunning = running.isRunning
        for player in [clickPlayer, tonePlayer, clipPlayer] {
            player.stop()
            if isRunning { player.play() }
        }
    }

    /// Brings the session and the existing engine back after a pause. Call on the main queue.
    func restart() throws {
        guard let running = engine else { throw AudioEngineHostError.notStarted }
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .measurement,
                                options: [.defaultToSpeaker, .allowBluetoothA2DP])
        try session.setActive(true)
        if !running.isRunning {
            running.prepare()
            try running.start()
        }
        guard running.isRunning else { throw AudioEngineHostError.notStarted }
        for player in [clickPlayer, tonePlayer, clipPlayer] { player.play() }
    }

    private func buffer(_ samples: [Float], format: AVAudioFormat) -> AVAudioPCMBuffer? {
        guard !samples.isEmpty,
              let pcm = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count))
        else { return nil }
        pcm.frameLength = AVAudioFrameCount(samples.count)
        samples.withUnsafeBufferPointer { source in
            pcm.floatChannelData![0].update(from: source.baseAddress!, count: samples.count)
        }
        return pcm
    }

    private func openClip(_ media: MediaRef) -> AVAudioFile? {
        if let cached = clipFile, cached.id == media.id { return cached.file }
        guard let url = clipURL(media), let file = try? AVAudioFile(forReading: url) else { return nil }
        clipFile = (media.id, file)
        return file
    }

    // MARK: - Observers

    private func addObservers() {
        guard observerTokens.isEmpty else { return }
        let center = NotificationCenter.default
        let interruption = center.addObserver(forName: AVAudioSession.interruptionNotification,
                                              object: nil, queue: .main) { [weak self] notification in
            guard let raw = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                  AVAudioSession.InterruptionType(rawValue: raw) == .began else { return }
            self?.onInterruption?()
        }
        let route = center.addObserver(forName: AVAudioSession.routeChangeNotification,
                                       object: nil, queue: .main) { [weak self] notification in
            guard let raw = notification.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt,
                  AVAudioSession.RouteChangeReason(rawValue: raw) == .oldDeviceUnavailable else { return }
            self?.onInterruption?()
        }
        let reset = center.addObserver(forName: AVAudioSession.mediaServicesWereResetNotification,
                                       object: nil, queue: .main) { [weak self] _ in
            self?.onInterruption?()
        }
        let configuration = center.addObserver(forName: .AVAudioEngineConfigurationChange,
                                               object: engine, queue: .main) { [weak self] _ in
            self?.onInterruption?()
        }
        observerTokens = [interruption, route, reset, configuration]
    }

    private func removeObservers() {
        for token in observerTokens { NotificationCenter.default.removeObserver(token) }
        observerTokens = []
    }
}
