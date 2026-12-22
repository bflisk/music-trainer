import Foundation
import MusicCore
import PracticeModel
@testable import PracticeEngine

typealias M = PracticeModel.Measurement

/// Returns the values in order, then repeats the last. Empty returns 0.
struct ScriptRandom: RandomSource {
    private let values: [Double]
    private var index = 0

    init(_ values: [Double]) {
        self.values = values
    }

    mutating func nextUnit() -> Double {
        guard !values.isEmpty else { return 0 }
        let value = values[min(index, values.count - 1)]
        index += 1
        return value
    }
}

struct MapStats: ItemStats {
    let table: [String: [Verdict]]

    init(_ table: [String: [Verdict]]) {
        self.table = table
    }

    func recentVerdicts(itemID: String) -> [Verdict] { table[itemID] ?? [] }
}

struct FakeSource: MediaSource {
    var capabilities: Set<MediaCapability> { Set(MediaCapability.allCases) }
}

struct FakeMedia: MediaLibrary {
    let missing: Set<UUID>

    init(missing: Set<UUID>) {
        self.missing = missing
    }

    func resolve(_ ref: MediaRef) -> (any MediaSource)? {
        missing.contains(ref.id) ? nil : FakeSource()
    }
}
