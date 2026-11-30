import SwiftUI
import DetectorKit

struct SummaryView: View {
    let summary: TestSummary
    let onClose: () -> Void

    private let parameters = Parameters()
    private let stringNames = ["low E", "A", "D", "G", "B", "high E"]

    var body: some View {
        NavigationStack {
            List {
                stringSection
                testSection
            }
            .navigationTitle("Summary")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Close") { onClose() }
                }
            }
        }
    }

    private var stringSection: some View {
        Section("Test 1, by string") {
            ForEach(0..<summary.perString.count, id: \.self) { index in
                monoRow(title: stringName(index), stats: summary.perString[index])
            }
        }
    }

    private var testSection: some View {
        Section("Tests") {
            monoRow(title: "Test 1, single notes", stats: summary.test1)
            monoRow(title: "Test 2, speed runs", stats: summary.test2)
            polyRow(title: "Test 3, intervals", stats: summary.test3)
            polyRow(title: "Test 4, chords", stats: summary.test4)
        }
    }

    private func stringName(_ index: Int) -> String {
        if index >= 0 && index < stringNames.count { return stringNames[index] }
        return "string \(index + 1)"
    }

    private func percent(_ value: Double) -> String {
        return "\(Int((value * 100).rounded()))%"
    }

    private func oneDecimal(_ value: Double) -> String {
        return String(format: "%.1f", value)
    }

    private func monoRow(title: String, stats: MonoStats) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title).font(.headline)
                Spacer()
                Text(stats.passes ? "PASS" : "FAIL")
                    .font(.headline)
                    .foregroundColor(stats.passes ? .green : .red)
            }
            Text("correct \(percent(stats.correctFraction)) (pass \(percent(parameters.passCorrectFraction)))")
            Text("corrected \(percent(stats.correctionRate)) (pass less than \(percent(parameters.passCorrectionRate)))")
            Text("95th percentile \(oneDecimal(stats.p95AlgorithmTimeMs)) ms (pass \(Int(parameters.passAlgorithmTimeMs)) ms)")
            Text("count \(stats.count)").foregroundColor(.gray)
        }
        .font(.subheadline)
    }

    private func polyRow(title: String, stats: PolyStats) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.headline)
            Text("name correct \(percent(stats.nameCorrectFraction))")
            Text("notes correct \(percent(stats.notesCorrectFraction))")
            Text("mean total time \(oneDecimal(stats.meanTotalTimeMs)) ms")
            Text("count \(stats.count)").foregroundColor(.gray)
        }
        .font(.subheadline)
    }
}
