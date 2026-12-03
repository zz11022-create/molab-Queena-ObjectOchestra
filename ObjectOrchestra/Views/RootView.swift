import SwiftUI

/// There is no Home screen: the app opens straight into the Studio (PRD §6).
/// On first launch that is the demo; afterwards, the last opened orchestra,
/// remembered with @AppStorage (class example 05-AppStorageDemo).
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
