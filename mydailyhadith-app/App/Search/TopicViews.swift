import HadithCore
import SwiftUI

/// HadeethEnc's topics under a parent (the 7 roots when `parentID` is nil), with their counts.
struct TopicList: View {
    @Environment(AppModel.self) private var model
    let parentID: Int?
    let requiredTranslation: ContentLanguage?

    var body: some View {
        let nodes = model.subtopics(of: parentID).filter { $0.count(requiring: requiredTranslation) > 0 }
        if !nodes.isEmpty {
            VStack(alignment: .leading, spacing: MDHSpacing.space3) {
                SectionHeading(parentID == nil ? "Topics" : "Subtopics")
                VStack(spacing: 0) {
                    ForEach(nodes) { node in
                        NavigationLink(value: AppRoute.topic(node.id)) { TopicRow(node: node, count: node.count(requiring: requiredTranslation)) }
                            .buttonStyle(.plain)
                        if node.id != nodes.last?.id { Divider().overlay(MDHColor.hairline) }
                    }
                }
                .background(MDHColor.surface, in: RoundedRectangle(cornerRadius: MDHRadius.radiusMd, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: MDHRadius.radiusMd, style: .continuous).strokeBorder(MDHColor.hairline))
            }
        }
    }
}

private struct TopicRow: View {
    @Environment(AppModel.self) private var model
    let node: TopicNode
    let count: Int

    var body: some View {
        HStack(spacing: MDHSpacing.space3) {
            if let title = node.topic.title(for: model.interfaceLanguage) {
                SourceText(title.text, language: title.language)
                    .mdhText(.headline, latinTracking: false)
                    .foregroundStyle(MDHColor.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            Text(count, format: .number)
                .mdhText(.caption)
                .foregroundStyle(MDHColor.inkMuted)
                .monospacedDigit()
            Image(systemName: "chevron.forward").font(.footnote).foregroundStyle(MDHColor.inkMuted).accessibilityHidden(true)
        }
        .padding(.horizontal, MDHSpacing.space4)
        .frame(minHeight: MDHSize.targetMin + MDHSpacing.space2)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// One topic: its subtopics, a way to search inside it, and the hadiths it lists.
struct TopicView: View {
    @Environment(AppModel.self) private var model
    let topicID: Int
    @Binding var searchPath: [AppRoute]
    @Binding var tab: AppTab
    @State private var showsUntranslated = false
    @State private var summaries: [Int: HadithSummary] = [:]

    var body: some View {
        let requiredTranslation = showsUntranslated ? nil : model.requiredTranslation
        let matches = model.topicMatches(topicID, requiring: requiredTranslation)
        let ids = matches.ids
        ScrollView {
            LazyVStack(alignment: .leading, spacing: MDHSpacing.space4) {
                if let node = model.topic(topicID), let title = node.topic.title(for: model.interfaceLanguage) {
                    SourceText(title.text, language: title.language)
                        .mdhText(.display, latinTracking: title.language != .ar)
                        .foregroundStyle(MDHColor.ink)
                        .accessibilityAddTraits(.isHeader)
                    Text("\(node.count(requiring: requiredTranslation)) hadiths").mdhText(.caption).foregroundStyle(MDHColor.inkMuted)
                }
                Button {
                    model.search?.topicID = topicID
                    tab = .search
                    searchPath = []
                } label: { Label("Search in this topic", systemImage: "magnifyingglass") }
                .buttonStyle(SecondaryButtonStyle())

                TopicList(parentID: topicID, requiredTranslation: requiredTranslation)

                if !ids.isEmpty {
                    SectionHeading("Hadiths")
                    ForEach(Array(ids.enumerated()), id: \.element) { index, id in
                        if let s = summaries[id] {
                            NavigationLink(value: AppRoute.reader(ReaderRoute(ids: ids, index: index))) {
                                ResultRow(summary: s)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                if matches.hiddenCount > 0, let language = requiredTranslation {
                    UntranslatedMatches(count: matches.hiddenCount, language: language) { showsUntranslated = true }
                }
            }
            .padding(.horizontal, MDHSpacing.space4)
            .padding(.vertical, MDHSpacing.space4)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .background(MDHColor.paper)
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: topicID) { showsUntranslated = false }
        .onChange(of: model.requiredTranslation) { showsUntranslated = false }
        .task(id: ids) { summaries = model.summaries(ids) }
    }
}
