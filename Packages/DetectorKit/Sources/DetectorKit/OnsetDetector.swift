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
    /// An onset needs three conditions. The level is at least `noiseFloorDb + dashMarginDb`.
    /// The level is at least `onsetRiseDb` more than the HIGHEST level of the previous
    /// `onsetLookbackHops` hops. At least `onsetRefractoryMs` passed since the last onset.
    public mutating func process(hop: [Float], hopStartSample: Int) -> Int? {
        let level = DSP.rmsDb(hop)
        currentLevelDb = level

        var previousLevel = noiseFloorDb
        if let highest = history.max() {
            previousLevel = highest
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
