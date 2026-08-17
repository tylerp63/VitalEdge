import SwiftUI
import FirebaseCore

@main
struct VitalEdgeApp: App {
    init() {
        FirebaseApp.configure()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
        }
    }
}
