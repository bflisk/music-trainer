import SwiftUI
import PracticeSession

// Placeholder; Task 15 replaces it.
struct RoutineListView: View {
    var body: some View {
        NavigationStack {
            List(SampleRoutines.routines(), id: \.id) { routine in
                Text(routine.name)
            }
            .navigationTitle("Routines")
        }
    }
}
