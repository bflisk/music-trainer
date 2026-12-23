import SwiftUI

struct RoutineListView: View {
    @EnvironmentObject private var model: PracticeViewModel

    var body: some View {
        NavigationStack(path: $model.path) {
            List(model.rows()) { row in
                Button {
                    model.path.append(.detail(row.id))
                } label: {
                    VStack(alignment: .leading) {
                        Text(row.name)
                        Text("\(row.motifCount) motifs   streak " + (row.streak.map(String.init) ?? "\u{2013}"))
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                }
            }
            .navigationTitle("Routines")
            .navigationDestination(for: Screen.self) { screen in
                switch screen {
                case .detail(let id): RoutineDetailView(routineID: id)
                case .practice: PracticeView()
                case .summary: SummaryView()
                }
            }
        }
        .alert("The history file is damaged.", isPresented: .constant(model.damagedHistory != nil)) {
            Button("Start a new history") { model.startNewHistory() }
            Button("Continue with no history") { model.continueWithoutHistory() }
        }
    }
}
