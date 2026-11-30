import Foundation

public struct SequenceMatch: Equatable, Sendable {
    public var matched: Int
    public var extra: Int
    public var missing: Int
    public var detectedMatched: [Bool]   // one flag per detected note

    public init(matched: Int, extra: Int, missing: Int, detectedMatched: [Bool]) {
        self.matched = matched
        self.extra = extra
        self.missing = missing
        self.detectedMatched = detectedMatched
    }
}

public enum SequenceMatcher {
    /// Compares two note sequences by order. `matched` is the length of the
    /// longest common subsequence.
    public static func match(expected: [Note], detected: [Note]) -> SequenceMatch {
        let m = expected.count
        let n = detected.count

        // table[i][j] is the length of the longest common subsequence of
        // expected[0..<i] and detected[0..<j].
        var table = Array(repeating: Array(repeating: 0, count: n + 1), count: m + 1)
        for i in 0..<m {
            for j in 0..<n {
                if expected[i] == detected[j] {
                    table[i + 1][j + 1] = table[i][j] + 1
                } else {
                    table[i + 1][j + 1] = max(table[i][j + 1], table[i + 1][j])
                }
            }
        }

        // Walk back from the end to find which detected notes are in the subsequence.
        var flags = Array(repeating: false, count: n)
        var i = m
        var j = n
        while i > 0 && j > 0 {
            if expected[i - 1] == detected[j - 1] {
                flags[j - 1] = true
                i -= 1
                j -= 1
            } else if table[i - 1][j] >= table[i][j - 1] {
                i -= 1
            } else {
                j -= 1
            }
        }

        let matched = table[m][n]
        return SequenceMatch(matched: matched,
                             extra: n - matched,
                             missing: m - matched,
                             detectedMatched: flags)
    }
}
