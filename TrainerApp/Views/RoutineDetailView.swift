import SwiftUI

struct RoutineDetailView: View {
    @EnvironmentObject private var model: PracticeViewModel
    let routineID: UUID

    var body: some View {
        let detail = model.detail(for: routineID)
        let name = model.routines.first(where: { $0.id == routineID })?.name ?? "Routine"
        List {
            Section {
                ForEach(detail.rows) { row in
                    Text("\(row.position)  \(row.name)  \(row.value)  \(row.end)")
                }
            }
            Section {
                Text("Routine laps: \(detail.laps)")
                ForEach(detail.problems, id: \.self) { problem in
                    Text(problem).foregroundColor(.red)
                }
            }
            Section {
                Button("Start") { model.start(routineID) }
                    .disabled(!detail.canStart)
            }
        }
        .navigationTitle(name)
        .alert(item: $model.question) { question in
            switch question {
            case .micDenied:
                return Alert(title: Text("The app needs the microphone to grade your playing."),
                             dismissButton: .default(Text("OK")))
            case .headphones:
                return Alert(title: Text("Headphones"),
                             message: Text("Grading with the mic is not reliable while this sound plays on the speaker."),
                             primaryButton: .default(Text("Run without grading")) { model.continueWithoutGrading() },
                             secondaryButton: .cancel(Text("Cancel")))
            }
        }
        .alert("Audio", isPresented: .constant(model.startError != nil)) {
            Button("OK") { model.dismissStartError() }
        } message: {
            Text(model.startError ?? "")
        }
    }
}
