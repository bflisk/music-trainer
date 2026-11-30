import Foundation

public struct Parameters: Equatable, Sendable {
    public var hopSize = 256
    public var stableFrameCount = 3
    public var onsetGroupWindowMs = 80.0
    public var dashMarginDb = 6.0
    public var dashHoldHops = 5
    public var silenceSeconds = 1.0
    public var defaultNoiseFloorDb = -60.0
    public var minNoiseFloorDb = -90.0
    public var onsetRiseDb = 3.0
    public var onsetLookbackHops = 8
    public var onsetRefractoryMs = 40.0
    public var fastWindowLong = 2048
    public var fastWindowShort = 1024
    public var fastMinWindow = 512
    public var fastLongBelowHz = 110.0        // A2
    public var yinThreshold = 0.15
    public var minFrequencyHz = 70.0
    public var maxFrequencyHz = 1400.0
    public var slowWindow = 8192
    public var slowMinWindow = 5120
    public var slowHopInterval = 1
    public var slowMinMidi = 40               // E2
    public var slowMaxMidi = 88               // E6
    public var slowHarmonicCount = 8
    public var slowHarmonicDecay = 0.84
    public var slowHarmonicToleranceRatio = 0.03
    public var slowRelativeSalience = 0.15
    public var slowMinFundamentalRatio = 0.05
    public var slowMaxNotes = 6
    public var stringLevelWindowMs = 100.0
    public var calibrationMaxOffsetCents = 100.0
    public var evaluationDelayMs = 600.0
    public var speedRunEndGapMs = 2000.0
    public var historyLimit = 500
    public var passCorrectFraction = 0.95
    public var passCorrectionRate = 0.05
    public var passAlgorithmTimeMs = 40.0
    public var passPercentile = 0.95
    public init() {}
}
