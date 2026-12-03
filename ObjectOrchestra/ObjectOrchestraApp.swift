import SwiftUI

/// App entry. Shared models use the iOS 17 pattern from class (Week 04):
/// `@Observable` classes held in `@State` and passed down with `.environment(...)`.
@main
struct ObjectOrchestraApp: App {
    @State private var library = OrchestraLibrary()
    @State private var sound = SoundEngine()
    /// Created once here (not in StudioView) because it owns MIDI endpoints.
    @State private var clock = LoopClock()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(library)
                .environment(sound)
                .environment(clock)
                .preferredColorScheme(.light)
        }
    }
}
