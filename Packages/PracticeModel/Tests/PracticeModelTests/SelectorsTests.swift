import XCTest
import MusicCore
@testable import PracticeModel

final class SelectorsTests: XCTestCase {
    private func items(_ n: Int) -> [PoolItem] {
        (0..<n).map { i in
            PoolItem(id: "\(i)/0/0", target: .note(pitchClass: i % 12, octave: 4), sourceIndex: i)
        }
    }

    func testOrderedContinuesAndWraps() {
        let s = OrderedSelector(settings: .empty); var st = SelectorState.start; var r: any RandomSource = SequenceRandom([0])
        let picks = (0..<5).map { _ in s.pick(from: items(3), state: &st, stats: nil, random: &r)! }
        XCTAssertEqual(picks, [0, 1, 2, 0, 1])
    }

    func testRandomExcludesPrevious() {
        let s = RandomSelector(settings: .empty); var st = SelectorState(previous: 0, cursor: 0); var r: any RandomSource = SequenceRandom([0.0])
        XCTAssertEqual(s.pick(from: items(3), state: &st, stats: nil, random: &r), 1)   // candidates are 1 and 2
        XCTAssertEqual(st.previous, 1)
    }

    func testOneItemPoolStillPicks() {                                                   // Review Focus 2
        let s = RandomSelector(settings: .empty); var st = SelectorState(previous: 0, cursor: 0); var r: any RandomSource = SequenceRandom([0.99])
        XCTAssertEqual(s.pick(from: items(1), state: &st, stats: nil, random: &r), 0)
        let w = WeightedSelector(settings: .empty)
        XCTAssertEqual(w.pick(from: items(1), state: &st, stats: nil, random: &r), 0)
    }

    func testEmptyPoolReturnsNil() {
        let s = RandomSelector(settings: .empty); var st = SelectorState.start; var r: any RandomSource = SequenceRandom([0])
        XCTAssertNil(s.pick(from: [], state: &st, stats: nil, random: &r))
    }

    func testWeightFormula() {
        XCTAssertEqual(WeightedSelector.weight(for: [], window: 20), 3)
        XCTAssertEqual(WeightedSelector.weight(for: [.pass, .pass], window: 20), 1)
        XCTAssertEqual(WeightedSelector.weight(for: [.fail, .fail], window: 20), 3)
        XCTAssertEqual(WeightedSelector.weight(for: [.fail, .pass, .pass, .pass], window: 20), 1.5)
        XCTAssertEqual(WeightedSelector.weight(for: [.fail, .fail, .pass, .pass], window: 2), 1)   // only the last 2 count
    }

    func testWeightedWalk() {
        // weights: item 0 = 1 (all pass), item 1 = 3 (all fail), item 2 = 3 (no history). Sum 7.
        let stats = TableStats(["0/0/0": [.pass, .pass], "1/0/0": [.fail, .fail]])
        let s = WeightedSelector(settings: Settings(values: ["excludePrevious": .bool(false)]))
        func pick(_ u: Double) -> Int? {
            var st = SelectorState.start; var r: any RandomSource = SequenceRandom([u])
            return s.pick(from: items(3), state: &st, stats: stats, random: &r)
        }
        XCTAssertEqual(pick(0.0), 0)      // r = 0
        XCTAssertEqual(pick(0.2), 1)      // r = 1.4
        XCTAssertEqual(pick(0.9), 2)      // r = 6.3
    }
}
