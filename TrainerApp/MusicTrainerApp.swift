import SwiftUI

@main
struct MusicTrainerApp: App {
    @StateObject private var model = PracticeViewModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RoutineListView()
                .environmentObject(model)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { model.appLeftTheForeground() }
        }
    }
}
