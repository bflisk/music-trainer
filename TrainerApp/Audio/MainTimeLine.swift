import Foundation
import PracticeSession

/// The time line on the main thread. One wake is pending at a time.
final class MainTimeLine: PracticeTimeLine {
    private var timer: DispatchSourceTimer?
    private var generation = 0

    var now: Double { HostTime.now() }

    func wake(at time: Double, _ action: @escaping () -> Void) {
        cancelWake()
        generation += 1
        arm(time: time, generation: generation, action: action)
    }

    func cancelWake() {
        generation += 1
        timer?.cancel()
        timer = nil
    }

    private func arm(time: Double, generation armed: Int, action: @escaping () -> Void) {
        timer?.cancel()
        let source = DispatchSource.makeTimerSource(queue: .main)
        let delay = max(0, time - HostTime.now())
        source.schedule(deadline: .now() + delay, leeway: .microseconds(100))
        source.setEventHandler { [weak self] in
            guard let self = self, self.generation == armed else { return }
            // The timer can fire a little early. Re-arm for the rest.
            if HostTime.now() < time {
                self.arm(time: time, generation: armed, action: action)
                return
            }
            self.timer?.cancel()
            self.timer = nil
            action()
        }
        timer = source
        source.resume()
    }
}
