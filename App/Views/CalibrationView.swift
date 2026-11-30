import SwiftUI
import DetectorKit

struct CalibrationView: View {
    @EnvironmentObject var model: AppModel

    private let stringNames = ["low E", "A", "D", "G", "B", "high E"]

    var body: some View {
        VStack(spacing: 16) {
            prompt
            if model.hasStoredCalibration {
                Button("Skip") { model.skipCalibration() }
                    .buttonStyle(.bordered)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black.ignoresSafeArea())
    }

    @ViewBuilder
    private var prompt: some View {
        if let index = model.calibrationStringIndex {
            if index >= 0 && index < stringNames.count {
                VStack(spacing: 8) {
                    Text("Play the open \(stringNames[index]) string")
                        .font(.system(size: 40, weight: .bold))
                    Text("String \(index + 1) of 6")
                        .font(.title2)
                        .foregroundColor(.gray)
                }
            } else {
                Text("Done")
                    .font(.system(size: 40, weight: .bold))
            }
        } else {
            Text("Stay silent")
                .font(.system(size: 40, weight: .bold))
        }
    }
}
