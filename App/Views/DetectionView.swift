import SwiftUI
import DetectorKit

struct DetectionView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        VStack(spacing: 8) {
            testPrompt
            Spacer()
            Text(model.displayed?.name ?? "—")
                .font(.system(size: 96, weight: .bold))
                .minimumScaleFactor(0.3)
                .lineLimit(1)
            Text(model.displayed?.rawLine ?? " ")
                .font(.system(size: 28))
                .minimumScaleFactor(0.5)
                .lineLimit(1)
            Text(timesLine)
                .font(.system(size: 16))
                .foregroundColor(.gray)
                .lineLimit(1)
            Spacer()
        }
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black)
    }

    @ViewBuilder
    private var testPrompt: some View {
        if model.mode == .test, let item = model.currentTestItem {
            VStack(spacing: 6) {
                Text(item.prompt)
                    .font(.title3)
                    .multilineTextAlignment(.center)
                countIn
            }
            .padding(.top, 8)
        }
    }

    @ViewBuilder
    private var countIn: some View {
        if let beat = model.countInBeat {
            Text("\(beat)")
                .font(.system(size: 48, weight: .bold))
        } else if model.waitingForCountIn {
            Button("Start count-in") { model.startCountIn() }
                .buttonStyle(.borderedProminent)
        }
    }

    private var timesLine: String {
        var parts: [String] = []
        parts.append("algorithm \(formatMs(model.displayedAlgorithmMs))")
        parts.append("total \(formatMs(model.displayedTotalMs))")
        if let cents = model.displayed?.centsOffset {
            parts.append(formatCents(cents))
        }
        return parts.joined(separator: " · ")
    }

    private func formatMs(_ value: Double?) -> String {
        guard let value = value else { return "–" }
        return "\(Int(value.rounded())) ms"
    }

    private func formatCents(_ cents: Double) -> String {
        let rounded = Int(cents.rounded())
        let sign = rounded >= 0 ? "+" : "-"
        return "\(sign)\(abs(rounded)) cents"
    }
}
