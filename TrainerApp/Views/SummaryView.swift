import SwiftUI

struct SummaryView: View {
    @EnvironmentObject private var model: PracticeViewModel

    var body: some View {
        List {
            if let run = model.finished {
                Section {
                    Text(run.routineName).font(.headline)
                    Text(run.score.map { "Score: \(Int($0.rounded()))" } ?? "Score: none")
                }
                Section {
                    ForEach(run.lines) { line in
                        Text("\(line.name)   \(line.text)")
                    }
                    if run.withoutPoints > 0 {
                        Text("\(run.withoutPoints) motifs earn no points")
                    }
                }
                Section {
                    if let streak = run.streak { Text("Streak: \(streak)") }
                    if let note = run.streakNote { Text(note) }
                    if run.saveFailed { Text("The run was not saved.") }
                }
            }
            Section {
                Button("Done") { model.done() }
            }
        }
        .navigationTitle("Summary")
        .navigationBarBackButtonHidden(true)
    }
}
