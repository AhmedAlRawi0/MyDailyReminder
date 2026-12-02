import HadithCore
import SwiftUI

/// Save, Folders, Copy with reference and Share, under a hadith (DESIGN.md 7, HadithCard).
struct HadithActions: View {
    @Environment(AppModel.self) private var model
    let record: HadithRecord
    @State private var showsFolders = false

    var body: some View {
        let isSaved = model.saved.isSaved(record.id)
        HStack(spacing: MDHSpacing.space1) {
            Button {
                model.updateSaved { $0.toggle(record.id) }
            } label: {
                ActionLabel(title: isSaved ? "Saved.action" : "Save", systemImage: isSaved ? "bookmark.fill" : "bookmark")
            }
            .accessibilityLabel(Text(isSaved ? "Remove from Saved" : "Save"))

            Button { showsFolders = true } label: {
                ActionLabel(title: "Folders", systemImage: model.saved.folders(containing: record.id).isEmpty ? "folder" : "folder.fill")
            }
            .accessibilityLabel(Text("Add to folders"))

            Button { model.copy(record) } label: { ActionLabel(title: "Copy", systemImage: "doc.on.doc") }
                .accessibilityLabel(Text("Copy with reference"))

            ShareMenu(record: record)
        }
        .buttonStyle(.plain)
        .foregroundStyle(MDHColor.ink)
        .sheet(isPresented: $showsFolders) { FolderPicker(hadithID: record.id) }
    }
}

private struct ActionLabel: View {
    let title: LocalizedStringKey
    let systemImage: String

    var body: some View {
        VStack(spacing: 2) {
            Image(systemName: systemImage).font(.body).frame(height: 22)
            Text(title).mdhText(.caption, latinTracking: false)
        }
        .frame(maxWidth: .infinity, minHeight: MDHSize.targetMin)
        .contentShape(Rectangle())
    }
}

/// Share as image (when the whole hadith fits), as text with its reference, or the HadeethEnc link.
private struct ShareMenu: View {
    @Environment(AppModel.self) private var model
    let record: HadithRecord

    var body: some View {
        Menu {
            if let scale = model.shareImageScale(for: record) {
                let app = model, r = record
                ShareLink(item: ShareImageItem { ShareCard.render(record: r, app: app, scale: scale, pixelScale: 3)?.pngData() },
                          preview: SharePreview(Text("HadeethEnc no. \(record.id, format: .number.grouping(.never))"))) {
                    Label("Share as image", systemImage: "photo")
                }
            }
            ShareLink(item: model.referenceText(for: record)) { Label("Share as text", systemImage: "text.quote") }
            if let link = record.translation(for: model.interfaceLanguage)?.fields.link ?? record.fields[.en]?.link,
               let url = URL(string: link) {
                ShareLink(item: url) { Label("Share HadeethEnc link", systemImage: "link") }
            }
        } label: {
            ActionLabel(title: "Share", systemImage: "square.and.arrow.up")
        }
    }
}
