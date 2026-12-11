import SwiftUI
import SwiftData

@main
struct StudyRaceApp: App {
    @State private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(appState)
                .onAppear {
                    // Request notification permission gently on first launch; user can also toggle in Settings.
                    let hasAsked = UserDefaults.standard.bool(forKey: "studyrace.notificationsAsked")
                    if !hasAsked {
                        NotificationService.shared.requestPermission()
                        UserDefaults.standard.set(true, forKey: "studyrace.notificationsAsked")
                    }
                }
        }
        .modelContainer(PersistenceService.shared.container)
    }
}
