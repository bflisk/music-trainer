import AVFoundation
import Foundation
import DetectorKit

/// A block of mic samples from one audio callback.
struct AudioChunk {
    var samples: [Float]
    var firstSampleIndex: Int     // counts from the last start()
    var hostSeconds: Double       // capture time of the first sample, same clock as ProcessInfo.systemUptime
}

enum AudioInputError: Error {
    case noInput
}

/// State that only the sink block touches. A new instance is made for each engine start,
/// so the sample index starts at 0 after every start() and every restart.
private final class SinkState {
    var nextSampleIndex: Int = 0
}

/// Configures the audio session, captures the mic with low delay, and delivers chunks on `queue`.
/// Call `start()` and `stop()` on the main queue.
final class AudioInput {
    let queue = DispatchQueue(label: "AudioInput.chunks", qos: .userInteractive)
    var onChunk: ((AudioChunk) -> Void)?              // called on `queue`
    var onRestart: ((SessionInfo) -> Void)?           // called on the main queue after a route change or an interruption

    var pendingChunks: Int {
        pendingLock.lock()
        defer { pendingLock.unlock() }
        return pendingCount
    }

    private let pendingLock = NSLock()
    private var pendingCount = 0

    private var engine: AVAudioEngine?
    private var observerTokens: [NSObjectProtocol] = []
    private var restartScheduled = false

    /// Seconds per mach host time unit. Computed once.
    private let hostTicksToSeconds: Double = {
        var timebase = mach_timebase_info_data_t()
        mach_timebase_info(&timebase)
        return Double(timebase.numer) / Double(timebase.denom) / 1_000_000_000.0
    }()

    init() {}

    deinit {
        removeObservers()
        engine?.stop()
        engine = nil
    }

    // MARK: - Permission

    /// Asks for mic permission. The completion runs on the main queue.
    func requestPermission(_ completion: @escaping (Bool) -> Void) {
        AVAudioApplication.requestRecordPermission(completionHandler: { granted in
            DispatchQueue.main.async {
                completion(granted)
            }
        })
    }

    // MARK: - Start and stop

    /// Configures the session, starts the engine, and returns the real session values.
    func start() throws -> SessionInfo {
        stopEngine()
        let info = try startSessionAndEngine()
        addObserversIfNeeded()
        return info
    }

    func stop() {
        removeObservers()
        restartScheduled = false
        stopEngine()
    }

    // MARK: - Engine

    private func startSessionAndEngine() throws -> SessionInfo {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.record, mode: .measurement, options: [])
        try session.setPreferredSampleRate(48000)
        try session.setPreferredIOBufferDuration(Double(Parameters().hopSize) / 48000.0)
        try session.setActive(true)

        let newEngine = AVAudioEngine()
        let input = newEngine.inputNode
        let format = input.outputFormat(forBus: 0)
        // A zero format means no mic or no permission. Connecting with it raises an
        // Objective-C exception that Swift cannot catch, so throw before the connect call.
        guard format.sampleRate > 0, format.channelCount > 0 else {
            throw AudioInputError.noInput
        }

        let state = SinkState()
        let ticksToSeconds = hostTicksToSeconds
        let sink = AVAudioSinkNode(receiverBlock: { [weak self] (timestamp, frameCount, inputData) -> OSStatus in
            guard let self = self else { return noErr }
            let buffers = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: inputData))
            guard buffers.count > 0 else { return noErr }
            let channel0 = buffers[0]
            guard let data = channel0.mData else { return noErr }
            let bytesFrames = Int(channel0.mDataByteSize) / MemoryLayout<Float>.size
            let frames = min(Int(frameCount), bytesFrames)
            guard frames > 0 else { return noErr }

            // This copy allocates on the audio thread. It is a known compromise for this probe.
            let floats = data.assumingMemoryBound(to: Float.self)
            let samples = Array(UnsafeBufferPointer(start: floats, count: frames))

            let hostSeconds: Double
            if timestamp.pointee.mFlags.contains(.hostTimeValid) {
                hostSeconds = Double(timestamp.pointee.mHostTime) * ticksToSeconds
            } else {
                hostSeconds = ProcessInfo.processInfo.systemUptime
            }

            let chunk = AudioChunk(samples: samples,
                                   firstSampleIndex: state.nextSampleIndex,
                                   hostSeconds: hostSeconds)
            state.nextSampleIndex += frames

            self.pendingLock.lock()
            self.pendingCount += 1
            self.pendingLock.unlock()

            self.queue.async { [weak self] in
                guard let self = self else { return }
                self.onChunk?(chunk)
                self.pendingLock.lock()
                self.pendingCount -= 1
                self.pendingLock.unlock()
            }
            return noErr
        })

        newEngine.attach(sink)
        newEngine.connect(input, to: sink, format: format)
        newEngine.prepare()
        try newEngine.start()
        engine = newEngine

        return SessionInfo(
            sampleRate: session.sampleRate,
            bufferFrames: Int((session.ioBufferDuration * session.sampleRate).rounded()),
            inputDelayMs: session.inputLatency * 1000,
            inputName: session.currentRoute.inputs.first?.portName ?? "unknown"
        )
    }

    private func stopEngine() {
        engine?.stop()
        engine = nil
    }

    // MARK: - Restart

    /// Stops the engine, starts it again, and calls `onRestart`.
    /// If the start fails, the input stays stopped. The observers stay, so a later route change can retry.
    private func restart() {
        restartScheduled = false
        stopEngine()
        do {
            let info = try startSessionAndEngine()
            onRestart?(info)
        } catch {
            stopEngine()
        }
    }

    /// Route changes arrive several times in a row. This collapses them into one restart.
    private func scheduleRestart() {
        if restartScheduled { return }
        restartScheduled = true
        DispatchQueue.main.async { [weak self] in
            guard let self = self, self.restartScheduled else { return }
            self.restart()
        }
    }

    // MARK: - Observers

    private func addObserversIfNeeded() {
        guard observerTokens.isEmpty else { return }
        let center = NotificationCenter.default

        let routeToken = center.addObserver(forName: AVAudioSession.routeChangeNotification,
                                            object: nil,
                                            queue: .main) { [weak self] notification in
            guard let self = self else { return }
            guard let info = notification.userInfo,
                  let reasonValue = info[AVAudioSessionRouteChangeReasonKey] as? UInt,
                  let reason = AVAudioSession.RouteChangeReason(rawValue: reasonValue) else { return }
            // .categoryChange is left out on purpose. The setCategory call in start() causes it,
            // and a restart for it starts a restart loop.
            switch reason {
            case .newDeviceAvailable, .oldDeviceUnavailable:
                self.scheduleRestart()
            default:
                break
            }
        }

        let interruptionToken = center.addObserver(forName: AVAudioSession.interruptionNotification,
                                                   object: nil,
                                                   queue: .main) { [weak self] notification in
            guard let self = self else { return }
            guard let info = notification.userInfo,
                  let typeValue = info[AVAudioSessionInterruptionTypeKey] as? UInt,
                  let type = AVAudioSession.InterruptionType(rawValue: typeValue) else { return }
            switch type {
            case .began:
                self.restartScheduled = false
                self.stopEngine()
            case .ended:
                self.restart()
            @unknown default:
                break
            }
        }

        observerTokens = [routeToken, interruptionToken]
    }

    private func removeObservers() {
        let center = NotificationCenter.default
        for token in observerTokens {
            center.removeObserver(token)
        }
        observerTokens = []
    }
}
