import SwiftUI

/// App 入口。共享的数据模型用课上第 4 周讲的 iOS 17 写法：
/// `@Observable` 类放在 `@State` 里，再用 `.environment(...)` 传给下面的页面。
@main
struct ObjectOrchestraApp: App {
    @State private var library = OrchestraLibrary()
    @State private var sound = SoundEngine()
    /// 在这里只创建一次（不放在 StudioView 里），因为它持有 MIDI 接收端。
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
