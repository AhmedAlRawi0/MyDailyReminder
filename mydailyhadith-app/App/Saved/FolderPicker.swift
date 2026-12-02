import HadithCore
import SwiftUI

/// Files one hadith in any number of folders, or in a new one (SPEC 5.4). Filing saves it.
struct FolderPicker: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let hadithID: Int
    @State private var newName = ""

    var body: some View {
        NavigationStack {
            List {
                if !model.saved.folders.isEmpty {
                    Section {
                        ForEach(model.saved.folders) { folder in
                            let inside = folder.hadithIDs.contains(hadithID)
                            Button {
                                model.updateSaved { $0.setHadith(hadithID, inFolder: folder.id, !inside) }
                            } label: {
                                HStack {
                                    Text(verbatim: folder.name).mdhText(.body).foregroundStyle(MDHColor.ink)
                                    Spacer()
                                    if inside { Image(systemName: "checkmark").foregroundStyle(MDHColor.lapis) }
                                }
                            }
                            .accessibilityAddTraits(inside ? .isSelected : [])
                        }
                    }
                }
                Section {
                    HStack {
                        TextField(text: $newName, prompt: Text("New folder")) { Text("New folder") }
                            .mdhText(.body)
                            .onSubmit(create)
                        Button("Add", action: create)
                            .disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                } footer: {
                    Text("Adding a hadith to a folder also saves it.").mdhText(.caption)
                }
            }
            .scrollContentBackground(.hidden)
            .background(MDHColor.paper)
            .navigationTitle(Text("Folders"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }

    private func create() {
        model.updateSaved { lib in
            if let id = lib.createFolder(named: newName) { lib.setHadith(hadithID, inFolder: id, true) }
        }
        newName = ""
    }
}

/// A private note on a saved hadith, kept apart from the hadith (SPEC 5.4).
struct NoteEditor: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let hadithID: Int
    @State private var text = ""

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: MDHSpacing.space2) {
                TextEditor(text: $text)
                    .mdhText(.body)
                    .scrollContentBackground(.hidden)
                    .padding(MDHSpacing.space2)
                    .background(MDHColor.surfaceSunk, in: RoundedRectangle(cornerRadius: MDHRadius.radiusSm))
                    .overlay(RoundedRectangle(cornerRadius: MDHRadius.radiusSm).strokeBorder(MDHColor.edge))
                    .onChange(of: text) { _, new in
                        if new.count > SavedLibrary.maxNoteLength { text = String(new.prefix(SavedLibrary.maxNoteLength)) }
                    }
                Text("Only you can see this note. It is not included when you copy or share.")
                    .mdhText(.caption).foregroundStyle(MDHColor.inkMuted)
            }
            .padding(MDHSpacing.space4)
            .background(MDHColor.paper)
            .navigationTitle(Text("Your note"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        model.updateSaved { $0.setNote(text, for: hadithID) }
                        dismiss()
                    }
                }
            }
            .onAppear { text = model.saved.note(for: hadithID) }
        }
    }
}
