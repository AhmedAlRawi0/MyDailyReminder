import HadithCore
import SwiftUI

/// The reader (SPEC 5.2): one hadith in full. Swipe, or use Previous and Next, to move through the list it came from.
struct ReaderView: View {
    @Environment(AppModel.self) private var model
    let route: ReaderRoute
    @State private var index: Int
    @State private var showsDisplayOptions = false

    init(route: ReaderRoute) {
        self.route = route
        _index = State(initialValue: route.index)
    }

    var body: some View {
        TabView(selection: $index) {
            ForEach(Array(route.ids.enumerated()), id: \.offset) { position, id in
                ReaderPage(id: id).tag(position)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        .background(MDHColor.paper)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(MDHColor.paper, for: .navigationBar, .bottomBar)
        .toolbar(.hidden, for: .tabBar)  // a reading screen: Previous and Next take the bottom
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showsDisplayOptions = true } label: {
                    Label("Text size", systemImage: "textformat.size")
                }
                .popover(isPresented: $showsDisplayOptions) {
                    DisplayOptions().presentationCompactAdaptation(.popover)
                }
            }
            ToolbarItemGroup(placement: .bottomBar) {
                Button { withAnimation { index -= 1 } } label: { Label("Previous", systemImage: "chevron.backward") }
                    .disabled(index == 0)
                Spacer()
                Button { withAnimation { index += 1 } } label: { Label("Next", systemImage: "chevron.forward") }
                    .disabled(index >= route.ids.count - 1)
            }
        }
    }
}

/// Text size and showing the Arabic, both remembered.
private struct DisplayOptions: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: MDHSpacing.space4) {
            Stepper(value: Binding(get: { model.settings.textScale },
                                   set: { v in model.updateSettings { $0.textScale = v } }),
                    in: Settings.textScaleRange, step: Settings.textScaleStep) {
                Text("Text size \(model.settings.textScale, format: .percent.precision(.fractionLength(0)))")
                    .mdhText(.body)
            }
            if model.interfaceLanguage != .ar {
                Toggle(isOn: Binding(get: { model.settings.showArabic },
                                     set: { v in model.updateSettings { $0.showArabic = v } })) {
                    Text("Show the Arabic").mdhText(.body)
                }
            }
        }
        .foregroundStyle(MDHColor.ink)
        .padding(MDHSpacing.space5)
        .frame(minWidth: 300)
    }
}

private struct ReaderPage: View {
    @Environment(AppModel.self) private var model
    let id: Int
    @State private var editingNote = false

    var body: some View {
        ScrollView {
            if let record = model.hadith(id) {
                content(record).frame(maxWidth: 640).frame(maxWidth: .infinity)
            }
        }
        .background(MDHColor.paper)
    }

    @ViewBuilder
    private func content(_ record: HadithRecord) -> some View {
        let scale = model.settings.textScale
        let arabic = model.showsArabic ? record.arabic : nil
        let translation = record.translation(for: model.interfaceLanguage)
        let source = translation?.fields ?? record.arabic

        VStack(alignment: .leading, spacing: MDHSpacing.space6) {
            VStack(alignment: .leading, spacing: MDHSpacing.space5) {
                HStack(spacing: MDHSpacing.space2) {
                    DaraMark()
                    Text("HadeethEnc no. \(record.id, format: .number.grouping(.never))")
                        .mdhText(.caption).foregroundStyle(MDHColor.inkMuted)
                }
                if let arabic { ArabicText(arabic.hadithText, style: .hadithAr, scale: scale) }
                if let translation {
                    if translation.isFallback { TranslationFallbackNote() }
                    SourceText(translation.fields.hadithText, language: translation.language)
                        .mdhText(.hadith, scale: scale)
                        .foregroundStyle(MDHColor.ink)
                }
                if let source { SourceLine(fields: source, language: translation?.language ?? .ar) }
            }
            .accessibilityElement(children: .combine)

            VStack(spacing: MDHSpacing.space3) {
                Rectangle().fill(MDHColor.hairline).frame(height: 1).accessibilityHidden(true)
                HadithActions(record: record)
            }

            note(record.id)

            section("Explanation", arabic: arabic?.explanation, translated: translation?.fields.explanation,
                    language: translation?.language, scale: scale)
            benefits(arabic: arabic?.benefits, translated: translation?.fields.benefits,
                     language: translation?.language, scale: scale)
            topics(record.id)

            if let link = source?.link ?? record.fields[.en]?.link, let url = URL(string: link) {
                Link(destination: url) { Text("Open on HadeethEnc") }
                    .buttonStyle(QuietButtonStyle())
            }
        }
        .padding(.horizontal, MDHSpacing.space4)
        .padding(.vertical, MDHSpacing.space5)
    }

    @ViewBuilder
    private func section(_ title: LocalizedStringKey, arabic: String?, translated: String?,
                         language: ContentLanguage?, scale: Double) -> some View {
        let a = arabic.flatMap { DisplayText.hasContent($0) ? $0 : nil }
        let t = translated.flatMap { DisplayText.hasContent($0) ? $0 : nil }
        if a != nil || t != nil {
            VStack(alignment: .leading, spacing: MDHSpacing.space3) {
                SectionHeading(title)
                if let a { ArabicText(a, style: .explanationAr, scale: scale) }
                if let t, let language {
                    SourceText(t, language: language).mdhText(.explanation, scale: scale).foregroundStyle(MDHColor.ink)
                }
            }
        }
    }

    @ViewBuilder
    private func benefits(arabic: String?, translated: String?, language: ContentLanguage?, scale: Double) -> some View {
        let a = arabic.map(DisplayText.benefitLines) ?? []
        let t = translated.map(DisplayText.benefitLines) ?? []
        if !a.isEmpty || !t.isEmpty {
            VStack(alignment: .leading, spacing: MDHSpacing.space3) {
                SectionHeading("Benefits")
                if !a.isEmpty {
                    VStack(alignment: .leading, spacing: MDHSpacing.space2) {
                        ForEach(Array(a.enumerated()), id: \.offset) { _, line in
                            ArabicText(line, style: .explanationAr, scale: scale)
                        }
                    }
                }
                if !t.isEmpty, let language {
                    VStack(alignment: .leading, spacing: MDHSpacing.space2) {
                        ForEach(Array(t.enumerated()), id: \.offset) { _, line in
                            SourceText(line, language: language).mdhText(.explanation, scale: scale)
                                .foregroundStyle(MDHColor.ink)
                        }
                    }
                }
            }
        }
    }

    /// The user's own note, set apart from the hadith (SPEC 5.4). Shown for saved hadiths.
    @ViewBuilder
    private func note(_ id: Int) -> some View {
        if model.saved.isSaved(id) {
            let text = model.saved.note(for: id)
            VStack(alignment: .leading, spacing: MDHSpacing.space2) {
                HStack {
                    Text("Your note").mdhText(.label).foregroundStyle(MDHColor.inkMuted)
                    Spacer()
                    Button(text.isEmpty ? "Add a note" : "Edit") { editingNote = true }
                        .buttonStyle(QuietButtonStyle())
                }
                if !text.isEmpty {
                    Text(verbatim: text).mdhText(.body).foregroundStyle(MDHColor.ink)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(MDHSpacing.space4)
            .background(MDHColor.surfaceSunk, in: RoundedRectangle(cornerRadius: MDHRadius.radiusMd, style: .continuous))
            .sheet(isPresented: $editingNote) { NoteEditor(hadithID: id) }
        }
    }

    @ViewBuilder
    private func topics(_ id: Int) -> some View {
        let topics = model.topics(of: id).compactMap { t in t.title(for: model.interfaceLanguage).map { (t.id, $0) } }
        if !topics.isEmpty {
            VStack(alignment: .leading, spacing: MDHSpacing.space3) {
                SectionHeading("Topics")
                FlowLayout(spacing: MDHSpacing.space2) {
                    ForEach(topics, id: \.0) { topicID, title in
                        NavigationLink(value: AppRoute.topic(topicID)) {
                            TopicTag(text: title.text, language: title.language)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}
