import Foundation

/// YIN pitch tracker for a single note.
public struct FastPitchDetector {
    public let parameters: Parameters

    public init(parameters: Parameters) {
        self.parameters = parameters
    }

    /// YIN on one window. Returns the frequency in Hz, or nil.
    public func estimate(window: [Float], sampleRate: Double) -> Double? {
        let n = window.count
        guard n >= 4, sampleRate > 0 else { return nil }

        // Reject non-finite samples and a window with an RMS of 0.
        var energy = 0.0
        for x in window {
            guard x.isFinite else { return nil }
            energy += Double(x) * Double(x)
        }
        guard energy > 0 else { return nil }

        // The integration length is half the window. The lag range comes from the frequency limits.
        let half = n / 2
        let tauMin = max(2, Int(sampleRate / parameters.maxFrequencyHz))
        let tauMax = min(half - 2, Int((sampleRate / parameters.minFrequencyHz).rounded(.up)))
        guard tauMin < tauMax else { return nil }

        // Step 1: the difference function for lags 0...tauMax + 1.
        // The cost is O(half * tauMax).
        let lagCount = tauMax + 2
        var diff = [Double](repeating: 0, count: lagCount)
        for tau in 1..<lagCount {
            var sum = 0.0
            for j in 0..<half {
                let delta = Double(window[j]) - Double(window[j + tau])
                sum += delta * delta
            }
            diff[tau] = sum
        }

        // Step 2: the cumulative mean normalized difference.
        var cmnd = [Double](repeating: 1, count: lagCount)
        var running = 0.0
        for tau in 1..<lagCount {
            running += diff[tau]
            cmnd[tau] = running > 0 ? diff[tau] * Double(tau) / running : 1
        }

        // Step 3: the first lag under the threshold, then the local minimum that follows.
        var found = -1
        var tau = tauMin
        while tau <= tauMax {
            if cmnd[tau] < parameters.yinThreshold {
                while tau + 1 <= tauMax && cmnd[tau + 1] < cmnd[tau] {
                    tau += 1
                }
                found = tau
                break
            }
            tau += 1
        }
        guard found > 0 else { return nil }

        // Step 4: parabolic interpolation around the chosen lag.
        let a = cmnd[found - 1]
        let b = cmnd[found]
        let c = cmnd[found + 1]
        let denominator = a - 2 * b + c
        var shift = 0.0
        if denominator > 0 {
            shift = 0.5 * (a - c) / denominator
            if shift > 1 { shift = 1 }
            if shift < -1 { shift = -1 }
        }
        let lag = Double(found) + shift
        guard lag > 0 else { return nil }
        let hz = sampleRate / lag
        guard hz >= parameters.minFrequencyHz && hz <= parameters.maxFrequencyHz else { return nil }
        return hz
    }

    /// `tail` has exactly parameters.fastWindowLong samples, newest last.
    public func estimate(tail: [Float], sampleRate: Double) -> Double? {
        let shortCount = min(parameters.fastWindowShort, tail.count)
        let short = Array(tail.suffix(shortCount))
        if let hz = estimate(window: short, sampleRate: sampleRate), hz >= parameters.fastLongBelowHz {
            return hz
        }
        return estimate(window: tail, sampleRate: sampleRate)
    }
}
