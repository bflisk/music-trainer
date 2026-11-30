import SwiftUI
import DetectorKit

struct TopBarView: View {
    @EnvironmentObject var model: AppModel
    @State private var shareURL: URL? = nil
    @State private var showShare = false

    var body: some View {
        HStack(spacing: 8) {
            modePicker
            Button("Recalibrate") { model.recalibrate() }
            Button("Clear") { model.clearHistory() }
            Button("Export CSV") { export() }
            if model.mode == .test {
                Button("Redo") { model.redoTestItem() }
            }
            Button(model.isRecordingWAV ? "Stop" : "Rec") { model.toggleWAVRecording() }
            Spacer()
        }
        .font(.caption)
        .buttonStyle(.bordered)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .sheet(isPresented: $showShare) {
            shareSheet
        }
    }

    private var modeBinding: Binding<AppModel.Mode> {
        let model = self.model
        return Binding(get: { model.mode }, set: { model.setMode($0) })
    }

    private var modePicker: some View {
        Picker("Mode", selection: modeBinding) {
            Text("Free").tag(AppModel.Mode.free)
            Text("Test").tag(AppModel.Mode.test)
        }
        .pickerStyle(.segmented)
        .frame(width: 140)
    }

    private func export() {
        if let url = model.exportCSV() {
            shareURL = url
            showShare = true
        }
    }

    @ViewBuilder
    private var shareSheet: some View {
        if let url = shareURL {
            ShareLink(item: url) {
                Label("Share CSV", systemImage: "square.and.arrow.up")
            }
            .padding()
        } else {
            Text("No file")
                .padding()
        }
    }
}
