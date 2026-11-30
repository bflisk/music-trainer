import Foundation

/// Finds the set of notes that sound together, from one FFT of `parameters.slowWindow` samples.
/// The method is harmonic summation with iterative removal.
public struct SlowPitchDetector {
    /// Extra bins that the removal sets to 0 on each side of every harmonic range.
    static let removalPadBins = 2

    private let parameters: Parameters
    private let fft: FFT

    public init(parameters: Parameters) {
        self.parameters = parameters
        self.fft = FFT(size: parameters.slowWindow)
    }

    /// `window` has exactly parameters.slowWindow samples. Returns the notes, low to high.
    public func detect(window: [Float], sampleRate: Double, offsetCents: Double) -> [Note] {
        var mags = fft.magnitudes(window)
        let count = mags.count
        var largest: Float = 0
        for m in mags where m > largest {
            largest = m
        }
        if !(largest > 0) { return [] }

        let minMidi = parameters.slowMinMidi
        let candidateCount = parameters.slowMaxMidi - minMidi + 1
        let harmonicCount = parameters.slowHarmonicCount
        if candidateCount <= 0 || harmonicCount <= 0 || parameters.slowMaxNotes <= 0 { return [] }

        let binHz = sampleRate / Double(fft.size)
        let nyquist = sampleRate / 2.0
        let tol = parameters.slowHarmonicToleranceRatio
        // A candidate counts only if the peak at its fundamental is at least this fraction
        // of its largest harmonic peak. This rule rejects sub-harmonic ghosts, for example
        // A#2 in a D minor chord, whose harmonics land on F4, D5, and F5.
        let minFundamentalRatio = parameters.slowMinFundamentalRatio

        // Weight of harmonic k + 1 is decay^k.
        var weights = [Double](repeating: 0, count: harmonicCount)
        for k in 0..<harmonicCount {
            weights[k] = pow(parameters.slowHarmonicDecay, Double(k))
        }

        // Bin range of each harmonic of each candidate. highs == -1 means "skipped".
        var lows = [Int](repeating: 0, count: candidateCount * harmonicCount)
        var highs = [Int](repeating: -1, count: candidateCount * harmonicCount)
        for c in 0..<candidateCount {
            let f0 = Note(midi: minMidi + c).frequency(offsetCents: offsetCents)
            for k in 0..<harmonicCount {
                let f = f0 * Double(k + 1)
                if f >= nyquist { continue }
                let lo = max(0, Int(floor(f * (1.0 - tol) / binHz)))
                let hi = min(count - 1, Int(ceil(f * (1.0 + tol) / binHz)))
                if lo > hi { continue }
                lows[c * harmonicCount + k] = lo
                highs[c * harmonicCount + k] = hi
            }
        }

        var accepted: [Int] = []
        var first = 0.0
        while accepted.count < parameters.slowMaxNotes {
            // Salience of every candidate on the current spectrum.
            var best = -1
            var bestSalience = 0.0
            for c in 0..<candidateCount {
                var salience = 0.0
                var fundamentalPeak: Float = 0
                var maxPeak: Float = 0
                for k in 0..<harmonicCount {
                    let index = c * harmonicCount + k
                    let hi = highs[index]
                    if hi < 0 { continue }
                    var peak: Float = 0
                    var b = lows[index]
                    while b <= hi {
                        if mags[b] > peak { peak = mags[b] }
                        b += 1
                    }
                    salience += weights[k] * Double(peak)
                    if k == 0 { fundamentalPeak = peak }
                    if peak > maxPeak { maxPeak = peak }
                }
                if Double(fundamentalPeak) < minFundamentalRatio * Double(maxPeak) {
                    salience = 0
                }
                if salience > bestSalience {
                    bestSalience = salience
                    best = c
                }
            }

            if best < 0 || bestSalience <= 0 { break }
            if accepted.isEmpty { first = bestSalience }
            if bestSalience < parameters.slowRelativeSalience * first { break }
            accepted.append(minMidi + best)

            // Remove the note: set to 0 every bin that its salience read, plus the padding.
            let pad = SlowPitchDetector.removalPadBins
            for k in 0..<harmonicCount {
                let index = best * harmonicCount + k
                let hi = highs[index]
                if hi < 0 { continue }
                let start = max(0, lows[index] - pad)
                let end = min(count - 1, hi + pad)
                var b = start
                while b <= end {
                    mags[b] = 0
                    b += 1
                }
            }
        }

        accepted.sort()
        return accepted.map { Note(midi: $0) }
    }
}
