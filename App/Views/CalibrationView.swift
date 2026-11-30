import SwiftUI
import DetectorKit

struct CalibrationView: View {
    @EnvironmentObject var model: AppModel

    private let stringNames = ["low E", "A", "D", "G", "B", "high E"]
    private let captureNames = ["Low E", "A", "D", "G", "B", "High E"]

    var body: some View {
        VStack(spacing: 16) {
            prompt
            captureList
            Button(model.hasStoredCalibration ? "Skip (use last calibration)" : "Skip (no calibration)") {
                model.skipCalibration()
            }
            .buttonStyle(.bordered)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black.ignoresSafeArea())
    }

    private var captureList: some View {
        VStack(spacing: 4) {
            ForEach(model.calibrationCaptures, id: \.stringIndex) { capture in
                Text(captureLine(capture))
                    .font(.system(size: 20, design: .monospaced))
                    .foregroundColor(.white)
            }
        }
    }

    private func captureLine(_ capture: StringCapture) -> String {
        var name = ""
        if capture.stringIndex >= 0 && capture.stringIndex < captureNames.count {
            name = captureNames[capture.stringIndex]
        }
        var cents = 0
        if capture.centsFromExpected.isFinite {
            cents = Int(capture.centsFromExpected.rounded())
        }
        let sign = cents >= 0 ? "+" : "-"
        return "\(name): \(capture.detected.name) \(sign)\(abs(cents)) cents"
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
