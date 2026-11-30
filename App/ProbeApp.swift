import SwiftUI
import DetectorKit

@main
struct ProbeApp: App {
    var body: some Scene {
        WindowGroup {
            Text("hop \(Parameters().hopSize)")
        }
    }
}
