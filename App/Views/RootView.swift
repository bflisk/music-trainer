import SwiftUI
import DetectorKit

struct RootView: View {
    @EnvironmentObject var model: AppModel
    @State private var showSummary = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            content
        }
        .foregroundColor(.white)
        .preferredColorScheme(.dark)
        .onAppear { model.onAppear() }
        .onChange(of: model.summary != nil) { _, newValue in
            showSummary = newValue
        }
        .sheet(isPresented: $showSummary) {
            summarySheet
        }
    }

    @ViewBuilder
    private var content: some View {
        switch model.phase {
        case .needsPermission:
            Color.black.ignoresSafeArea()
        case .permissionDenied:
            Text("The app needs the microphone. Turn it on in Settings.")
                .font(.title2)
                .multilineTextAlignment(.center)
                .padding()
        case .calibrating:
            CalibrationView()
        case .running:
            RunningView()
        }
    }

    @ViewBuilder
    private var summarySheet: some View {
        if let summary = model.summary {
            SummaryView(summary: summary) { showSummary = false }
        } else {
            Color.black
        }
    }
}

private struct RunningView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            TopBarView()
            panes
            DebugLineView()
        }
    }

    private var panes: some View {
        GeometryReader { proxy in
            HStack(spacing: 0) {
                DetectionView()
                    .frame(width: proxy.size.width * 0.7)
                HistoryBarView()
                    .frame(width: proxy.size.width * 0.3)
            }
        }
    }
}

private struct DebugLineView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        Text(line)
            .font(.system(size: 12))
            .foregroundColor(.gray)
            .lineLimit(1)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 2)
    }

    private var line: String {
        guard let info = model.session else {
            return "queue \(model.pendingChunks)"
        }
        let rate = Int(info.sampleRate.rounded())
        let delay = String(format: "%.1f", info.inputDelayMs)
        return "\(rate) Hz · \(info.bufferFrames) frames · \(delay) ms input delay · \(info.inputName) · queue \(model.pendingChunks)"
    }
}
