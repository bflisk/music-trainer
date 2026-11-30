import Foundation

public struct OnsetDetector {
    private let sampleRate: Double
    private let noiseFloorDb: Double
    private let parameters: Parameters
    private var history: [Double] = []
    private var lastOnsetSample: Int? = nil

    public private(set) var currentLevelDb: Double = -120

    public init(sampleRate: Double, noiseFloorDb: Double, parameters: Parameters) {
        self.sampleRate = sampleRate
        self.noiseFloorDb = noiseFloorDb
        self.parameters = parameters
    }

    /// `hop` has exactly parameters.hopSize samples. Returns the onset sample, or nil.
    public mutating func process(hop: [Float], hopStartSample: Int) -> Int? {
        let level = DSP.rmsDb(hop)
        currentLevelDb = level

        var previousLevel = noiseFloorDb
        if let lowest = history.min() {
            previousLevel = lowest
        }

        var isOnset = false
        if level >= noiseFloorDb + parameters.dashMarginDb
            && level >= previousLevel + parameters.onsetRiseDb {
            if let last = lastOnsetSample {
                let elapsedMs = Double(hopStartSample - last) * 1000.0 / sampleRate
                isOnset = elapsedMs >= parameters.onsetRefractoryMs
            } else {
                isOnset = true
            }
        }

        history.append(level)
        if history.count > parameters.onsetLookbackHops {
            history.removeFirst(history.count - parameters.onsetLookbackHops)
        }

        if isOnset {
            lastOnsetSample = hopStartSample
            return hopStartSample
        }
        return nil
    }
}
