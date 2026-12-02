import HadithCore
import SwiftUI
import UniformTypeIdentifiers

/// The shared image (SPEC 5.5, DESIGN.md 7): the hadith whole, its source, and the credits, always in
/// the Day palette. Offered only when the whole text fits (`ShareImageRule`).
struct ShareCard: View {
    let record: HadithRecord
    let interface: ContentLanguage
    let showsArabic: Bool
    let scale: Double

    var body: some View {
        let translation = record.translation(for: interface)
        let source = translation?.fields ?? record.arabic
        VStack(alignment: .leading, spacing: MDHSpacing.space5) {
            HStack(spacing: MDHSpacing.space2) {
                DaraMark()
                Text("HadeethEnc no. \(record.id, format: .number.grouping(.never))")
                    .mdhText(.caption).foregroundStyle(MDHColor.inkMuted)
            }
            if record.showsArabic(for: interface, preference: showsArabic), let arabic = record.arabic {
                ArabicText(arabic.hadithText, style: .hadithAr, scale: scale)
            }
            if let translation {
                SourceText(translation.fields.hadithText, language: translation.language)
                    .mdhText(.hadith, scale: scale)
                    .foregroundStyle(MDHColor.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if let source { SourceLine(fields: source, language: translation?.language ?? .ar) }
            Spacer(minLength: 0)
            Rectangle().fill(MDHColor.hairline).frame(height: 1)
            HStack {
                Text(verbatim: "HadeethEnc.com").mdhText(.caption).foregroundStyle(MDHColor.inkMuted)
                Spacer()
                Text("MyDailyHadith").mdhText(.label).foregroundStyle(MDHColor.ink)
            }
        }
        .padding(MDHSpacing.space6)
        .frame(width: ShareImageRule.width)
        .frame(minHeight: ShareImageRule.minHeight, alignment: .top)
        .background(MDHColor.paper)
        .environment(\.colorScheme, .light)
        .dynamicTypeSize(.large)
    }

    @MainActor
    static func render(record: HadithRecord, app: AppModel, scale: Double, pixelScale: CGFloat) -> UIImage? {
        let card = ShareCard(record: record, interface: app.interfaceLanguage, showsArabic: app.showsArabic, scale: scale)
        let renderer = ImageRenderer(content: card)
        renderer.proposedSize = ProposedViewSize(width: ShareImageRule.width, height: nil)
        renderer.scale = pixelScale
        return renderer.uiImage
    }
}

/// A share-sheet item that renders the card only when the user picks it.
struct ShareImageItem: Transferable {
    let render: @MainActor @Sendable () -> Data?

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { item in
            await item.render() ?? Data()
        }
        .suggestedFileName("Hadith.png")
    }
}
