import SwiftUI
import DetectorKit

struct HistoryBarView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        List {
            ForEach(model.entries) { entry in
                HistoryRow(entry: entry)
                    .listRowBackground(Color.black)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Color.black)
    }
}

private struct HistoryRow: View {
    let entry: HistoryEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Text(entry.event.displayed?.kind.rawValue ?? "–")
                    .font(.caption2)
                if entry.event.corrected {
                    Text("↻").font(.caption2)
                }
            }
            Text(entry.event.displayed?.name ?? "–")
                .font(.headline)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            Text(entry.event.displayed?.rawLine ?? "")
                .font(.caption)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            Text(timesText)
                .font(.caption2)
        }
        .foregroundColor(rowColor)
    }

    private var rowColor: Color {
        guard let result = entry.test else { return .white }
        if result.superseded { return .gray }
        return result.nameCorrect ? .green : .red
    }

    private var timesText: String {
        let algorithm = entry.event.displayedPath?.algorithmTimeMs
        var total = entry.slowTotalTimeMs
        if let path = entry.event.displayedPath, let fast = entry.event.fast, path == fast {
            total = entry.fastTotalTimeMs
        }
        return "\(format(algorithm)) / \(format(total)) ms"
    }

    private func format(_ value: Double?) -> String {
        guard let value = value else { return "–" }
        return "\(Int(value.rounded()))"
    }
}
