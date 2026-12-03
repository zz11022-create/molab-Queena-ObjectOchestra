import SwiftUI

/// Your orchestras: open, rename, delete, or start a new one. The demo is always pinned on top.
struct LibraryView: View {
    let close: () -> Void

    @Environment(OrchestraLibrary.self) private var library
    @State private var orchestraToDelete: Orchestra?
    @State private var orchestraToRename: Orchestra?
    @State private var renameText = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    row(for: library.demo, subtitle: "Demo · 4 objects")

                    ForEach(library.orchestras) { orchestra in
                        row(for: orchestra, subtitle: subtitle(for: orchestra))
                            .contextMenu {
                                Button {
                                    renameText = orchestra.name
                                    orchestraToRename = orchestra
                                } label: {
                                    Label("Rename", systemImage: "pencil")
                                }
                                Button(role: .destructive) {
                                    orchestraToDelete = orchestra
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                    }

                    Button {
                        close()
                        library.startNewOrchestra()
                    } label: {
                        Label("New orchestra", systemImage: "plus")
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .padding(.top, 8)

                    if !library.orchestras.isEmpty {
                        Text("Touch and hold an orchestra to rename or delete it.")
                            .font(.system(size: 12, design: .rounded))
                            .foregroundStyle(Color.softInk)
                    }
                }
                .padding(20)
            }
            .background(DreamyBackground())
            .navigationTitle("Your orchestras")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done", action: close)
                }
            }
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
    }

    private func subtitle(for orchestra: Orchestra) -> String {
        let count = orchestra.objects.count
        let objects = count == 1 ? "1 object" : "\(count) objects"
        return "\(objects) · \(orchestra.updatedAt.formatted(.relative(presentation: .named)))"
    }

    private func row(for orchestra: Orchestra, subtitle: String) -> some View {
        let isCurrent = orchestra.id == library.currentID
        return Button {
            library.open(orchestra.id)
            close()
        } label: {
            HStack(spacing: 14) {
                HStack(spacing: -12) {
                    if orchestra.objects.isEmpty {
                        Image(systemName: "plus")
                            .foregroundStyle(Color.softInk)
                            .frame(width: 44, height: 44)
                            .background(Circle().fill(Color.white.opacity(0.7)))
                    }
                    ForEach(orchestra.objects.prefix(4)) { object in
                        ObjectArtwork(object: object, size: 44)
                    }
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(orchestra.name)
                        .font(.system(size: 17, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color.ink)
                        .lineLimit(1)
                    Text(subtitle)
                        .font(.system(size: 13, design: .rounded))
                        .foregroundStyle(Color.softInk)
                }
                Spacer(minLength: 0)
                if isCurrent {
                    Image(systemName: "waveform")
                        .foregroundStyle(Color.ink)
                        .accessibilityLabel("Open now")
                }
            }
            .padding(14)
            .background(Color.white.opacity(isCurrent ? 0.85 : 0.6), in: RoundedRectangle(cornerRadius: 22))
        }
        .buttonStyle(.plain)
    }
}
