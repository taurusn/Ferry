import SwiftUI
import UniformTypeIdentifiers
import FerryKit

/// The Layouts mode (PRD 6.11, screen 9): your layouts and the starters, to play, edit, duplicate, share,
/// import and delete.
struct LayoutsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.palette) private var palette
    @State private var importing = false
    @State private var confirmDelete: FerryLayout?

    private var library: LayoutLibrary { .shared }

    var body: some View {
        @Bindable var library = library
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Eyebrow(text: "Layouts")
                Text("Buttons, sticks and regions for games, talks and films. A layout can open by itself with its app.")
                    .font(Tok.sans(14)).foregroundStyle(palette.text).padding(.top, 8)
                HStack(spacing: 10) {
                    Button { newLayout() } label: { Label("New layout", systemImage: "plus") }
                        .buttonStyle(LoomButtonStyle(height: 44))
                    Button { importing = true } label: { Label("Import", systemImage: "square.and.arrow.down") }
                        .buttonStyle(LoomButtonStyle(kind: .line, height: 44))
                }
                .padding(.top, 16)

                VStack(spacing: 0) {
                    ForEach(library.layouts) { l in
                        LayoutRow(layout: l, linkedToFront: isLinkedToFront(l),
                                  play: { library.play(l) },
                                  edit: { library.edit(l) },
                                  duplicate: { library.duplicate(l) },
                                  delete: { confirmDelete = l })
                    }
                }
                .padding(.top, 14)
                .overlay(alignment: .top) { Rectangle().fill(palette.line).frame(height: 1).padding(.top, 14) }

                if library.layouts.isEmpty {
                    Text("No layouts here yet. Make one, import a file, or add back the starters.")
                        .font(Tok.sans(14)).foregroundStyle(palette.text).padding(.top, 4)
                }

                if !library.missingStarters.isEmpty {
                    Button { library.restoreStarters() } label: {
                        Text(library.missingStarters.count == 1 ? "Add back the \(library.missingStarters[0].name) starter" : "Add back the starter layouts")
                            .font(Tok.sans(14, medium: true)).foregroundStyle(palette.head)
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 14)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Toggle(isOn: $library.autoOpen) {
                        Text("Open linked layouts automatically").font(Tok.sans(15, medium: true)).foregroundStyle(palette.head)
                    }
                    .tint(palette.accent)
                    Text(library.autoOpen
                         ? "When a linked app comes to the front on the Mac, its layout opens, whatever mode Ferry is in."
                         : "Linked layouts open by themselves only while Layouts is open.")
                        .font(Tok.sans(12.5)).foregroundStyle(palette.text.opacity(0.85)).fixedSize(horizontal: false, vertical: true)
                }
                .padding(.top, 26)
            }
            .padding(.horizontal, 10).padding(.top, 10).padding(.bottom, 20)
        }
        .scrollIndicators(.hidden)
        .onAppear { library.startWatching() }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.ferryLayout, .json, .data], allowsMultipleSelection: true) { result in
            guard case .success(let urls) = result else { return }
            for u in urls { library.importFile(at: u) }
        }
        .confirmationDialog("Delete \(confirmDelete?.name ?? "")?", isPresented: Binding(get: { confirmDelete != nil }, set: { if !$0 { confirmDelete = nil } }),
                            titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                if let l = confirmDelete { library.delete(l.id) }
                confirmDelete = nil
            }
        } message: {
            Text(confirmDelete.map { FerryLayout.isStarter($0.id) ? "You can add the starter back from this list." : "This cannot be undone." } ?? "")
        }
    }

    private func isLinkedToFront(_ l: FerryLayout) -> Bool {
        guard let front = model.connection?.frontApp?.bundleID else { return false }
        return l.linkedApps.contains(front)
    }

    private func newLayout() {
        let n = library.layouts.filter { $0.name.hasPrefix("My layout") }.count
        let l = FerryLayout(name: n == 0 ? "My layout" : "My layout \(n + 1)", background: .paper, orientation: .portrait)
        library.save(l)
        library.edit(l)
    }
}

struct LayoutRow: View {
    let layout: FerryLayout
    let linkedToFront: Bool
    let play: () -> Void
    let edit: () -> Void
    let duplicate: () -> Void
    let delete: () -> Void
    @Environment(\.palette) private var palette

    private var subtitle: String {
        if !layout.linkedApps.isEmpty {
            return "Opens with " + layout.linkedApps.prefix(3).map { LayoutLibrary.shared.appName($0) }.joined(separator: ", ")
        }
        let n = layout.controls.count
        return "\(n == 1 ? "1 control" : "\(n) controls") · \(layout.orientation.name)"
    }

    var body: some View {
        HStack(spacing: 12) {
            Button(action: play) {
                HStack(spacing: 12) {
                    LayoutThumbnail(layout: layout)
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(layout.name).font(Tok.sans(15, medium: true)).foregroundStyle(palette.head).lineLimit(1)
                            if layout.locked { Icon(name: "lock", size: 12).foregroundStyle(palette.quiet).accessibilityLabel("Locked") }
                        }
                        Text(subtitle).font(Tok.sans(12.5)).foregroundStyle(palette.quiet).lineLimit(1)
                    }
                    Spacer(minLength: 4)
                    if linkedToFront {
                        Text("IN FRONT").font(Tok.sans(10, medium: true, fixed: true)).tracking(1.2).foregroundStyle(palette.head)
                            .padding(.horizontal, 7).padding(.vertical, 4)
                            .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(palette.line))
                            .accessibilityLabel("Its app is in front on the Mac")
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Play \(layout.name)")
            .accessibilityHint(subtitle)

            Menu {
                Button(action: play) { Label("Play", systemImage: "play") }
                Button(action: edit) { Label(layout.locked ? "Open in the editor" : "Edit", systemImage: "slider.horizontal.3") }
                Button(action: duplicate) { Label("Duplicate", systemImage: "plus.square.on.square") }
                ShareLink(item: LayoutFile(layout: layout), preview: SharePreview(layout.name, image: Image(systemName: "gamecontroller"))) {
                    Label("Share", systemImage: "square.and.arrow.up")
                }
                Divider()
                Button(role: .destructive, action: delete) { Label("Delete", systemImage: "trash") }
            } label: {
                Icon(name: "ellipsis", size: 18).foregroundStyle(palette.head).frame(width: 40, height: 40).glass()
            }
            .accessibilityLabel("More for \(layout.name)")
        }
        .padding(.vertical, 8)
        .frame(minHeight: 72)
        .overlay(alignment: .bottom) { Rectangle().fill(palette.line).frame(height: 1) }
        .contextMenu {
            Button(action: play) { Label("Play", systemImage: "play") }
            Button(action: edit) { Label("Edit", systemImage: "slider.horizontal.3") }
            Button(action: duplicate) { Label("Duplicate", systemImage: "plus.square.on.square") }
            Button(role: .destructive, action: delete) { Label("Delete", systemImage: "trash") }
        }
    }
}
