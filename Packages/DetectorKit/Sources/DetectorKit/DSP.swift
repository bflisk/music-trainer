import Foundation

public enum DSP {
    /// RMS level in dB relative to full scale (1.0), clamped to -120...0.
    /// NaN and infinite samples count as 0. An empty array returns -120.
    public static func rmsDb(_ samples: [Float]) -> Double {
        if samples.isEmpty { return -120 }
        var sum = 0.0
        for s in samples {
            if s.isNaN || s.isInfinite { continue }
            let v = Double(s)
            sum += v * v
        }
        let rms = (sum / Double(samples.count)).squareRoot()
        if rms <= 0 { return -120 }
        let db = 20.0 * log10(rms)
        return min(0, max(-120, db))
    }

    /// Periodic Hann window: 0.5 * (1 - cos(2 pi i / n)).
    public static func hann(_ n: Int) -> [Float] {
        return hannDouble(n).map { Float($0) }
    }

    static func hannDouble(_ n: Int) -> [Double] {
        if n <= 0 { return [] }
        if n == 1 { return [1] }
        var w = [Double](repeating: 0, count: n)
        for i in 0..<n {
            w[i] = 0.5 * (1.0 - cos(2.0 * Double.pi * Double(i) / Double(n)))
        }
        return w
    }
}

public final class FFT {
    public let size: Int
    private let window: [Double]
    private let cosTable: [Double]
    private let sinTable: [Double]
    private let bitReversed: [Int]

    public init(size: Int) {
        precondition(size >= 2 && (size & (size - 1)) == 0, "FFT size must be a power of two")
        self.size = size
        self.window = DSP.hannDouble(size)
        var cosT = [Double](repeating: 0, count: size / 2)
        var sinT = [Double](repeating: 0, count: size / 2)
        for k in 0..<(size / 2) {
            let angle = 2.0 * Double.pi * Double(k) / Double(size)
            cosT[k] = cos(angle)
            sinT[k] = -sin(angle)
        }
        self.cosTable = cosT
        self.sinTable = sinT
        var bits = 0
        while (1 << bits) < size { bits += 1 }
        var rev = [Int](repeating: 0, count: size)
        for i in 0..<size {
            var x = i
            var r = 0
            for _ in 0..<bits {
                r = (r << 1) | (x & 1)
                x >>= 1
            }
            rev[i] = r
        }
        self.bitReversed = rev
    }

    /// Applies a Hann window, then returns the magnitudes of bins 0..<size/2 with no scaling.
    /// Missing input samples count as 0. Input samples past `size` are ignored.
    public func magnitudes(_ input: [Float]) -> [Float] {
        var re = [Double](repeating: 0, count: size)
        var im = [Double](repeating: 0, count: size)
        let count = min(input.count, size)
        for i in 0..<count {
            re[bitReversed[i]] = Double(input[i]) * window[i]
        }
        var len = 2
        while len <= size {
            let half = len / 2
            let step = size / len
            var start = 0
            while start < size {
                for j in 0..<half {
                    let wr = cosTable[j * step]
                    let wi = sinTable[j * step]
                    let a = start + j
                    let b = a + half
                    let tr = re[b] * wr - im[b] * wi
                    let ti = re[b] * wi + im[b] * wr
                    re[b] = re[a] - tr
                    im[b] = im[a] - ti
                    re[a] = re[a] + tr
                    im[a] = im[a] + ti
                }
                start += len
            }
            len *= 2
        }
        var out = [Float](repeating: 0, count: size / 2)
        for k in 0..<(size / 2) {
            out[k] = Float((re[k] * re[k] + im[k] * im[k]).squareRoot())
        }
        return out
    }
}
