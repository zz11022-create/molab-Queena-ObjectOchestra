import SwiftUI

/// 没有首页：App 直接打开 Studio（PRD §6）。
/// 第一次启动时打开 Demo；之后打开上次打开的乐团，
/// 用 @AppStorage 记住（课上示例 05-AppStorageDemo）。
struct RootView: View {
    @Environment(OrchestraLibrary.self) private var library
    @AppStorage("lastOpenedOrchestraID") private var lastOpenedID = ""
    @State private var showLibrary = false

    var body: some View {
        StudioView(orchestraID: library.currentID, openLibrary: { showLibrary = true })
            .id(library.currentID)
            .sheet(isPresented: $showLibrary) {
                LibraryView(close: { showLibrary = false })
            }
            .tint(.ink)
            .onAppear {
                if let id = UUID(uuidString: lastOpenedID) { library.restore(id) }
            }
            .onChange(of: library.currentID) { _, id in
                lastOpenedID = id.uuidString
            }
    }
}
