import Foundation
import PracticeModel

/// The recent verdicts of each pool item of one motif, for the weighted selector.
public struct HistoryItemStats: ItemStats {
    private let verdictsByItem: [String: [Verdict]]

    public init(runs: [RunRecord], motifID: UUID, contentVersion: Int, window: Int = StoreDefaults.statsWindow) {
        var collected: [String: [Verdict]] = [:]
        if window > 0 {
            // Sort by startedAt. The offset breaks ties, so equal dates keep the list order.
            let ordered = runs.enumerated().sorted { a, b in
                if a.element.startedAt != b.element.startedAt {
                    return a.element.startedAt < b.element.startedAt
                }
                return a.offset < b.offset
            }
            for entry in ordered {
                for attempt in entry.element.attempts {
                    guard attempt.motifID == motifID,
                          attempt.contentVersion == contentVersion,
                          let verdict = attempt.result.verdict else { continue }
                    collected[attempt.itemID, default: []].append(verdict)
                }
            }
            for (item, verdicts) in collected where verdicts.count > window {
                collected[item] = Array(verdicts.suffix(window))
            }
        }
        self.verdictsByItem = collected
    }

    public func recentVerdicts(itemID: String) -> [Verdict] {
        verdictsByItem[itemID] ?? []
    }
}
