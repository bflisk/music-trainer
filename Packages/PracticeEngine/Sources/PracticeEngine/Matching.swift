import Foundation

public struct OnsetMatch: Equatable, Sendable {
    public let onsetForTarget: [Int?]          // one entry per target: the index of its onset
    public let extras: [Int]                   // onset indexes, ascending
    public init(onsetForTarget: [Int?], extras: [Int]) {
        self.onsetForTarget = onsetForTarget
        self.extras = extras
    }
}

public enum OnsetMatcher {
    public static func match(targetsMs: [Double], onsetsMs: [Double], windowMs: Double) -> OnsetMatch {
        var onsetForTarget = [Int?](repeating: nil, count: targetsMs.count)
        var bestDistance = [Double](repeating: 0, count: targetsMs.count)
        var isExtra = [Bool](repeating: false, count: onsetsMs.count)

        for (i, onset) in onsetsMs.enumerated() {
            // Nearest target. A strict "<" keeps the earlier target on a tie.
            var nearest: Int? = nil
            var nearestDistance = Double.infinity
            for (j, target) in targetsMs.enumerated() {
                let d = abs(onset - target)
                if d < nearestDistance {
                    nearestDistance = d
                    nearest = j
                }
            }
            guard let j = nearest, nearestDistance <= windowMs else {
                isExtra[i] = true
                continue
            }
            // Onsets arrive in ascending index order. A strict "<" keeps the earlier onset on a tie.
            if let current = onsetForTarget[j] {
                if nearestDistance < bestDistance[j] {
                    isExtra[current] = true
                    onsetForTarget[j] = i
                    bestDistance[j] = nearestDistance
                } else {
                    isExtra[i] = true
                }
            } else {
                onsetForTarget[j] = i
                bestDistance[j] = nearestDistance
            }
        }

        var extras: [Int] = []
        for i in 0..<onsetsMs.count where isExtra[i] {
            extras.append(i)
        }
        return OnsetMatch(onsetForTarget: onsetForTarget, extras: extras)
    }
}

public enum ScoreCurve {
    public static func points(errorMs: Double, fullMs: Double, zeroMs: Double, maximum: Double) -> Double {
        let error = abs(errorMs)
        if error <= fullMs { return maximum }
        if error >= zeroMs { return 0 }
        return maximum * (zeroMs - error) / (zeroMs - fullMs)
    }
}
