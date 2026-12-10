import SwiftUI

/// 你的乐团列表：打开、重命名、删除，或新建一个。Demo 永远置顶。
struct LibraryView: View {
    let close: () -> Void

    @Environment(OrchestraLibrary.self) private var library
    @State private var orchestraToDelete: Orchestra?
    @State private var orchestraToRename: Orchestra?
    @State private var renameText = ""

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Library").font(.system(size: 28, weight: .regular)).tracking(-0.8)
                Spacer()
                Button { library.startNewOrchestra(); close() } label: {
                    Text("Create")
                }.buttonStyle(PrototypeButtonStyle(horizontalPadding: 18))
            }.padding(.top, 18).padding(.bottom, 22)
            HStack {
                Text("YOUR ALBUMS").font(.system(size: 11)).tracking(0.3)
                Spacer()
                Text("\(library.orchestras.count + 1)").font(.system(size: 11)).tracking(0.3)
            }.frame(minHeight: 20).padding(.vertical, 12)
                .overlay(alignment: .bottom) { Rectangle().fill(Color.ink.opacity(0.18)).frame(height: 1) }
            ScrollView(showsIndicators: false) {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible())], alignment: .leading, spacing: 24) {
                    ForEach(library.orchestras) { album($0) }
                    album(library.demo)
                }.padding(.top, 18).padding(.bottom, 24)
            }
        }
        .foregroundStyle(Color.ink)
            .alert("Rename orchestra", isPresented: Binding(
                get: { orchestraToRename != nil },
                set: { if !$0 { orchestraToRename = nil } }
            )) {
                TextField("Name", text: $renameText)
                Button("Save") {
                    if let orchestra = orchestraToRename { library.rename(orchestra.id, to: renameText) }
                    orchestraToRename = nil
                }
                Button("Cancel", role: .cancel) { orchestraToRename = nil }
            }
            .confirmationDialog("Delete \(orchestraToDelete?.name ?? "this orchestra")?",
                                isPresented: Binding(
                                    get: { orchestraToDelete != nil },
                                    set: { if !$0 { orchestraToDelete = nil } }
                                ),
                                titleVisibility: .visible) {
                Button("Delete orchestra", role: .destructive) {
                    if let orchestra = orchestraToDelete { library.delete(orchestra.id) }
                    orchestraToDelete = nil
                }
            } message: {
                Text("All its photos and recordings will be deleted. This can't be undone.")
            }
    }

    private func subtitle(for orchestra: Orchestra) -> String {
        let count = orchestra.objects.count
        let objects = count == 1 ? "1 object" : "\(count) objects"
        return "\(objects) · \(orchestra.updatedAt.formatted(.relative(presentation: .named)))"
    }

    private func album(_ orchestra: Orchestra) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Button { library.open(orchestra.id); close() } label: {
                VStack(alignment: .leading, spacing: 0) {
                    AlbumCover(id: orchestra.id)
                        .aspectRatio(1, contentMode: .fit)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                        .shadow(color: Color.ink.opacity(0.1), radius: 7, y: 4)
                    Text(orchestra.name).font(.system(size: 16, weight: .medium)).lineLimit(2).padding(.top, 12).padding(.bottom, 5)
                    Text("\(orchestra.objects.count) objects · \(Int(orchestra.beatsPerMinute)) BPM")
                        .font(.ooCaption).foregroundStyle(Color.softInk)
                }.contentShape(Rectangle())
            }.buttonStyle(.plain)
            HStack {
                Text(orchestra.isDemo ? "Demo" : orchestra.savedToLibrary == false ? "Draft" : orchestra.hasUnsavedChanges == true ? "Unsaved changes" : "Saved")
                if orchestra.id == library.currentID { Text("· Open") }
                Spacer(minLength: 0)
                if !orchestra.isDemo {
                    Menu {
                        Button("Rename", systemImage: "pencil") {
                            renameText = orchestra.name; orchestraToRename = orchestra
                        }
                        Button("Delete", systemImage: "trash", role: .destructive) { orchestraToDelete = orchestra }
                    } label: {
                        PrototypeIcon(name: "ellipsis").frame(width: 44, height: 44)
                    }.accessibilityLabel("Options for \(orchestra.name)")
                }
            }.font(.system(size: 11)).foregroundStyle(Color.softInk).frame(minHeight: 44)
        }
    }
}

/// UUID-derived artwork stays unchanged after renaming or relaunching.
struct AlbumCover: View {
    let id: UUID
    private var seed: Float {
        Float(id.uuidString.utf8.reduce(UInt32(0)) { ($0 &* 31) &+ UInt32($1) } % 100000)
    }
    var body: some View {
        let value = seed
        Group {
            if id == Orchestra.referenceID || id == Orchestra.demoID {
                Image(id == Orchestra.referenceID ? "reference_cover_draft" : "reference_cover_demo")
                    .resizable().scaledToFit()
            } else {
        Rectangle().fill(.white)
            .visualEffect { view, proxy in
                view.colorEffect(ShaderLibrary.orchestraCover(.float2(proxy.size), .float(value)))
            }
            }
        }.accessibilityHidden(true)
    }
}
