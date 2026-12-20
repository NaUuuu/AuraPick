import SwiftUI

@main
struct AuraPickApp: App {
    @StateObject private var store = PresetStore()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            MainContentView()
                .environmentObject(store)
                .preferredColorScheme(store.appearance.colorScheme)
        }
        .onChange(of: scenePhase) { newPhase in
            if newPhase == .inactive || newPhase == .background {
                store.save()
            }
        }
    }
}
