import XCTest
import Foundation
import PracticeStore
import PracticeModel

final class HistoryItemStatsTests: XCTestCase {
    func testVerdictsAcrossRunsOldestFirst() {
        let late = Make.run(day: Make.day(22), attempts: [Make.attempt(verdict: .fail), Make.attempt(verdict: .pass)])
        let early = Make.run(day: Make.day(21), routine: Make.otherRoutine, attempts: [Make.attempt(verdict: .pass)])
        let stats = HistoryItemStats(runs: [late, early], motifID: Make.motif, contentVersion: 1)
        XCTAssertEqual(stats.recentVerdicts(itemID: "i0"), [.pass, .fail, .pass])
        XCTAssertEqual(stats.recentVerdicts(itemID: "unknown"), [])
    }

    func testFilters() {
        let run = Make.run(day: Make.day(22), attempts: [
            Make.attempt(verdict: .pass, version: 2),
            Make.attempt(verdict: .fail, version: 1),              // old content version
            Make.attempt(verdict: nil, version: 2),                // nobody judged
            Make.attempt(verdict: .fail, version: 2, motif: Make.otherMotif),
            Make.attempt(item: "i1", verdict: .fail, version: 2),
        ])
        let stats = HistoryItemStats(runs: [run], motifID: Make.motif, contentVersion: 2)
        XCTAssertEqual(stats.recentVerdicts(itemID: "i0"), [.pass])
        XCTAssertEqual(stats.recentVerdicts(itemID: "i1"), [.fail])
    }

    func testWindow() {
        let attempts = (0..<25).map { Make.attempt(verdict: $0 < 5 ? .fail : .pass) }
        let run = Make.run(day: Make.day(22), attempts: attempts)
        let full = HistoryItemStats(runs: [run], motifID: Make.motif, contentVersion: 1)
        XCTAssertEqual(full.recentVerdicts(itemID: "i0"), Array(repeating: Verdict.pass, count: 20))
        let three = HistoryItemStats(runs: [run], motifID: Make.motif, contentVersion: 1, window: 3)
        XCTAssertEqual(three.recentVerdicts(itemID: "i0").count, 3)
        let zero = HistoryItemStats(runs: [run], motifID: Make.motif, contentVersion: 1, window: 0)
        XCTAssertEqual(zero.recentVerdicts(itemID: "i0"), [])
    }

    func testWindowKeepsTheLastVerdicts() {
        let verdicts: [Verdict] = [.fail, .fail, .pass, .fail, .pass, .pass]
        let run = Make.run(day: Make.day(22), attempts: verdicts.map { Make.attempt(verdict: $0) })
        let three = HistoryItemStats(runs: [run], motifID: Make.motif, contentVersion: 1, window: 3)
        XCTAssertEqual(three.recentVerdicts(itemID: "i0"), [.fail, .pass, .pass])
        let four = HistoryItemStats(runs: [run], motifID: Make.motif, contentVersion: 1, window: 4)
        XCTAssertEqual(four.recentVerdicts(itemID: "i0"), [.pass, .fail, .pass, .pass])
    }
}
