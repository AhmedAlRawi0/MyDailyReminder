import HadithCore
import SwiftUI

/// Saved (SPEC 5.4): the user's folders, then every saved hadith, newest first.
struct SavedView: View {
    @Environment(AppModel.self) private var model
    @State private var newFolder = false
    @State private var newName = ""
    @State private var renaming: SavedLibrary.Folder?
    @State private var summaries: [Int: HadithSummary] = [:]

    var body: some View {
        let ids = model.saved.items.map(\.hadithID)
        List {
            Section {
                Text("Saved")
                    .mdhText(.display)
                    .foregroundStyle(MDHColor.ink)
                    .accessibilityAddTraits(.isHeader)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: MDHSpacing.space4, leading: MDHSpacing.space4, bottom: 0, trailing: MDHSpacing.space4))
            }

            Section {
                ForEach(model.saved.folders) { folder in
                    NavigationLink(value: AppRoute.folder(folder.id)) {
                        HStack {
                            Label { Text(verbatim: folder.name).mdhText(.headline) } icon: { Image(systemName: "folder") }
                            Spacer()
                            Text(folder.hadithIDs.count, format: .number).mdhText(.caption).foregroundStyle(MDHColor.inkMuted)
                        }
                    }
                    .swipeActions {
                        Button(role: .destructive) { model.updateSaved { $0.deleteFolder(folder.id) } } label: { Label("Delete", systemImage: "trash") }
                        Button { renaming = folder; newName = folder.name } label: { Label("Rename", systemImage: "pencil") }
                    }
                }
                .onMove { from, to in model.updateSaved { lib in lib.moveFolders(fromOffsets: from, toOffset: to) } }
                Button { newName = ""; newFolder = true } label: { Label("New folder", systemImage: "folder.badge.plus") }
            } header: {
                Text("Folders").mdhText(.label)
            }
            .listRowBackground(MDHColor.surface)

            Section {
                if ids.isEmpty {
                    Text("Hadiths you save appear here. Tap Save under any hadith.")
                        .mdhText(.body).foregroundStyle(MDHColor.inkMuted)
                        .listRowBackground(Color.clear)
                }
                ForEach(Array(ids.enumerated()), id: \.element) { index, id in
                    if let s = summaries[id] {
                        ResultRow(summary: s)
                            .background { NavigationLink(value: AppRoute.reader(ReaderRoute(ids: ids, index: index))) { EmptyView() }.opacity(0) }  // the card, without List's chevron
                            .listRowInsets(EdgeInsets(top: MDHSpacing.space1, leading: MDHSpacing.space4, bottom: MDHSpacing.space1, trailing: MDHSpacing.space4))
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                            .swipeActions {
                                Button(role: .destructive) { model.updateSaved { $0.unsave(id) } } label: { Label("Remove from Saved", systemImage: "bookmark.slash") }
                            }
                    }
                }
            } header: {
                if !ids.isEmpty { Text("\(ids.count) saved").mdhText(.label) }
            }
        }
        .scrollContentBackground(.hidden)
        .frame(maxWidth: ReadingMeasure.single)
        .frame(maxWidth: .infinity)
        .background(MDHColor.paper)
        .toolbar(.hidden, for: .navigationBar)
        .task(id: ids) { summaries = model.summaries(ids) }
        .alert(Text("New folder"), isPresented: $newFolder) {
            TextField(text: $newName) { Text("Name") }
            Button("Create") { model.updateSaved { $0.createFolder(named: newName) } }
            Button("Cancel", role: .cancel) {}
        }
        .alert(Text("Rename folder"), isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
            TextField(text: $newName) { Text("Name") }
            Button("Rename") { if let f = renaming { model.updateSaved { $0.renameFolder(f.id, to: newName) } } }
            Button("Cancel", role: .cancel) {}
        }
    }
}

/// One folder's hadiths, in the order they were added (newest first).
struct FolderView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let folderID: UUID
    @State private var summaries: [Int: HadithSummary] = [:]
    @State private var renaming = false
    @State private var newName = ""
    @State private var confirmDelete = false

    var body: some View {
        let folder = model.saved.folders.first { $0.id == folderID }
        let ids = folder?.hadithIDs ?? []
        List {
            if let folder {
                Text(verbatim: folder.name)
                    .mdhText(.display).foregroundStyle(MDHColor.ink)
                    .accessibilityAddTraits(.isHeader)
                    .listRowBackground(Color.clear)
            }
            if ids.isEmpty {
                Text("Add hadiths to this folder with Folders under any hadith.")
                    .mdhText(.body).foregroundStyle(MDHColor.inkMuted).listRowBackground(Color.clear)
            }
            ForEach(Array(ids.enumerated()), id: \.element) { index, id in
                if let s = summaries[id] {
                    ResultRow(summary: s)
                        .background { NavigationLink(value: AppRoute.reader(ReaderRoute(ids: ids, index: index))) { EmptyView() }.opacity(0) }  // the card, without List's chevron
                        .listRowInsets(EdgeInsets(top: MDHSpacing.space1, leading: MDHSpacing.space4, bottom: MDHSpacing.space1, trailing: MDHSpacing.space4))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                        .swipeActions {
                            Button(role: .destructive) { model.updateSaved { $0.setHadith(id, inFolder: folderID, false) } } label: {
                                Label("Remove from folder", systemImage: "folder.badge.minus")
                            }
                        }
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .frame(maxWidth: ReadingMeasure.single)
        .frame(maxWidth: .infinity)
        .background(MDHColor.paper)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button { newName = folder?.name ?? ""; renaming = true } label: { Label("Rename folder", systemImage: "pencil") }
                    Button(role: .destructive) { confirmDelete = true } label: { Label("Delete folder", systemImage: "trash") }
                } label: { Label("Folder options", systemImage: "ellipsis.circle") }
            }
        }
        .task(id: ids) { summaries = model.summaries(ids) }
        .alert(Text("Rename folder"), isPresented: $renaming) {
            TextField(text: $newName) { Text("Name") }
            Button("Rename") { model.updateSaved { $0.renameFolder(folderID, to: newName) } }
            Button("Cancel", role: .cancel) {}
        }
        .confirmationDialog(Text("Delete this folder? Its hadiths stay in Saved."), isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete folder", role: .destructive) {
                model.updateSaved { $0.deleteFolder(folderID) }
                dismiss()
            }
        }
    }
}
