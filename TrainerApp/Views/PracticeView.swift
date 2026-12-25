import SwiftUI
import PracticeModel
import PracticeEngine
import PracticeSession

struct PracticeView: View {
    @EnvironmentObject private var model: PracticeViewModel
    @State private var paused = false

    var body: some View {
        let state = model.driverState
        
        List {
            if let plan = state.plan, let run = model.currentRun, plan.slotIndex < run.motifs.count {
                let motif = run.motifs[plan.slotIndex]
                let display = PromptText.display(plan: plan, motif: motif, instrument: run.instrument)
                Section {
                    Text("Lap \(plan.routineLap)  \u{00B7}  \(motif.name)  \u{00B7}  \(plan.slotIndex + 1) of \(run.motifs.count)")
                    if let progress = state.progress {
                        TimelineView(.animation) { _ in
                            Text(SessionText.progress(progress, now: model.now()))
                        }
                    }
                    Text(SessionText.value(plan.timeBase))
                    if let click = state.click, !click.cues.isEmpty {
                        TimelineView(.animation) { _ in
                            dots(click)
                        }
                    }
                }
                Section {
                    Text(display.title).font(.title2)
                    if let detail = display.detail { Text(detail) }
                    if let tab = display.tab {
                        ForEach(Array(tab.enumerated()), id: \.offset) { _, line in
                            Text(line).font(.system(.body, design: .monospaced))
                        }
                    }
                    timing(state: state, plan: plan)
                    if let feedback = state.feedback {
                        Text(SessionText.feedback(feedback))
                    }
                }
                if !plan.buttons.isEmpty {
                    Section {
                        ForEach(plan.buttons, id: \.self) { label in
                            Button(label) { model.tap(label) }
                        }
                    }
                }
                if state.selfGradeOpen {
                    Section {
                        Button("good") { model.selfGrade(.pass) }
                        Button("again") { model.selfGrade(.fail) }
                    }
                }
            }
            if model.bluetoothWarning {
                Text("Bluetooth: timing grades are not reliable.")
            }
            Section {
                Button("More") { model.more() }
                Button("Pause") {
                    model.pause()
                    paused = true
                }
            }
        }
        .navigationTitle("Practice")
        .navigationBarBackButtonHidden(true)
        
        .sheet(isPresented: $paused) {
            List {
                Button("Resume") {
                    paused = false
                    model.resume()
                }
                Button("Quit") {
                    paused = false
                    model.quit()
                }
            }
            .interactiveDismissDisabled()
        }
        .onChange(of: state.phase) { _, phase in
            if phase == .paused { paused = true }
        }
    }

    @ViewBuilder
    private func timing(state: DriverState, plan: AttemptPlan) -> some View {
        switch (state.phase, plan.timeBase) {
        case (.window(_, let end), .free):
            TimelineView(.animation) { _ in
                Text(secondsLeft(end - model.now()))
            }
        case (.window(let start, let end), .clip):
            TimelineView(.animation) { _ in
                ProgressView(value: min(1, max(0, (model.now() - start) / max(0.001, end - start))))
            }
        case (.countIn(_, let end), .clip):
            TimelineView(.animation) { _ in
                Text(secondsLeft(end - model.now()))
            }
        default:
            EmptyView()
        }
    }

    private func secondsLeft(_ seconds: Double) -> String {
        "\(Int(max(0, seconds).rounded(.up))) s"
    }

    private func dots(_ click: ClickRun) -> some View {
        let now = model.now()
        let perBar = max(1, click.beatsPerBar)
        var current = 0
        for (index, cue) in click.cues.enumerated() where click.startTime + cue.timeMs / 1000 <= now {
            current = index
        }
        let barStart = (current / perBar) * perBar
        let bar = Array(click.cues[barStart..<min(click.cues.count, barStart + perBar)])
        return HStack {
            ForEach(Array(bar.enumerated()), id: \.offset) { offset, cue in
                Text(barStart + offset == current ? "\u{25CF}" : "\u{25CB}")
                    .font(cue.kind == .accent ? .largeTitle : .body)
            }
        }
    }
}
