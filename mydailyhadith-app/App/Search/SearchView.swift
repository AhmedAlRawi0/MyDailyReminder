import HadithCore
import SwiftUI

/// Find evidence (SPEC 5.3): search, filters, and HadeethEnc's topics when nothing is typed.
struct SearchView: View {
    @Environment(AppModel.self) private var model
    @State private var showsFilters = false
    @FocusState private var fieldFocused: Bool

    var body: some View {
        if let search = model.search {
            content(search)
        }
    }

    private func content(_ search: SearchModel) -> some View {
        @Bindable var search = search
        return ScrollView {
            LazyVStack(alignment: .leading, spacing: MDHSpacing.space4) {
                Text("Search")
                    .mdhText(.display)
                    .foregroundStyle(MDHColor.ink)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, MDHSpacing.space4)

                HStack(spacing: MDHSpacing.space2) {
                    SearchField(text: $search.text, focused: $fieldFocused)
                    Button { showsFilters = true } label: {
                        Label("Filters", systemImage: search.hasFilters
                              ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
                            .labelStyle(.iconOnly)
                            .font(.title2)
                            .frame(minWidth: MDHSize.targetMin, minHeight: MDHSize.targetMin)
                    }
                    .tint(MDHColor.lapis)
                }

                if search.hasFilters { ActiveFilters(search: search) }

                if !search.isActive {
                    TopicList(parentID: nil, requiredTranslation: model.requiredTranslation)
                } else if search.results.isEmpty && search.hiddenCount == 0 {
                    Text("No hadith matches these words. Try fewer words, another spelling, or remove a filter.")
                        .mdhText(.body)
                        .foregroundStyle(MDHColor.inkMuted)
                        .padding(.top, MDHSpacing.space5)
                } else {
                    if !search.results.isEmpty { resultCount(search) }
                    ForEach(Array(search.results.enumerated()), id: \.element) { index, id in
                        if let summary = search.summary(id) {
                            NavigationLink(value: AppRoute.reader(ReaderRoute(ids: search.results, index: index))) {
                                ResultRow(summary: summary, query: search.query, isNumberHit: id == search.numberHit)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    if search.hiddenCount > 0, let language = model.requiredTranslation {
                        UntranslatedMatches(count: search.hiddenCount, language: language, reveal: search.revealUntranslated)
                    }
                }
            }
            .padding(.horizontal, MDHSpacing.space4)
            .padding(.bottom, MDHSpacing.space6)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.immediately)
        // A tap on empty space closes the keyboard; the field, buttons and rows keep their own taps.
        .background {
            MDHColor.paper.ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { fieldFocused = false }
        }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showsFilters) { FilterSheet(search: search) }
    }

    private func resultCount(_ search: SearchModel) -> some View {
        let count = search.results.count
        let text: Text = search.query.isEmpty
            ? Text("\(count) hadiths")
            : Text("\(count) hadiths mention “\(search.text.trimmingCharacters(in: .whitespaces))”")
        return text.mdhText(.caption).foregroundStyle(MDHColor.inkMuted)
    }
}

/// Reveals the remaining matches for this search or topic.
struct UntranslatedMatches: View {
    let count: Int
    let language: ContentLanguage
    let reveal: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: MDHSpacing.space1) {
            let message = language == .fr
                ? Text("\(count) more hadiths match and have no French translation.")
                : Text("\(count) more hadiths match and have no English translation.")
            message.mdhText(.caption).foregroundStyle(MDHColor.inkMuted)
            Button("Show them", action: reveal).buttonStyle(QuietButtonStyle())
        }
    }
}

/// The search field (DESIGN.md 7, SearchField).
private struct SearchField: View {
    @Binding var text: String
    var focused: FocusState<Bool>.Binding

    var body: some View {
        HStack(spacing: MDHSpacing.space2) {
            Image(systemName: "magnifyingglass").foregroundStyle(MDHColor.inkMuted).accessibilityHidden(true)
            TextField(text: $text, prompt: Text("Search hadith: a word, a topic, a narrator").foregroundStyle(MDHColor.inkMuted)) {
                Text("Search hadith")
            }
            .mdhText(.body)
            .foregroundStyle(MDHColor.ink)
            .focused(focused)
            .submitLabel(.search)
            .onSubmit { focused.wrappedValue = false }
            .autocorrectionDisabled()
            .textInputAutocapitalization(.never)
            if !text.isEmpty {
                Button { text = "" } label: {
                    Label("Clear", systemImage: "xmark.circle.fill").labelStyle(.iconOnly)
                }
                .foregroundStyle(MDHColor.inkMuted)
            }
        }
        .padding(.horizontal, MDHSpacing.space3)
        .frame(minHeight: MDHSize.targetMin)
        .background(MDHColor.surfaceSunk, in: RoundedRectangle(cornerRadius: MDHRadius.radiusSm))
        .overlay(RoundedRectangle(cornerRadius: MDHRadius.radiusSm).strokeBorder(MDHColor.edge))
    }
}

/// The filters in force, each removable.
private struct ActiveFilters: View {
    @Environment(AppModel.self) private var model
    let search: SearchModel

    var body: some View {
        FlowLayout(spacing: MDHSpacing.space2) {
            ForEach(GradeClass.allCases.filter(search.grades.contains), id: \.self) { g in
                FilterChip(label: Text(g.label), isOn: true) { search.grades.remove(g) }
            }
            ForEach(HadithCollection.allCases.filter(search.collections.contains), id: \.self) { c in
                FilterChip(label: Text(verbatim: c.label(model.interfaceLanguage)), isOn: true) { search.collections.remove(c) }
            }
            if let id = search.topicID, let title = model.topic(id)?.topic.title(for: model.interfaceLanguage) {
                FilterChip(label: Text(verbatim: title.text), isOn: true) { search.topicID = nil }
            }
        }
    }
}

/// Grade and collection filters (SPEC 5.3).
struct FilterSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let search: SearchModel

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: MDHSpacing.space5) {
                    VStack(alignment: .leading, spacing: MDHSpacing.space3) {
                        SectionHeading("Grade")
                        FlowLayout(spacing: MDHSpacing.space2) {
                            ForEach([GradeClass.authentic, .good], id: \.self) { g in
                                FilterChip(label: Text(g.label), isOn: search.grades.contains(g)) { toggle(&search.grades, g) }
                            }
                        }
                        Text("Hadiths whose grade carries a note or differs between narrations appear only without a grade filter.")
                            .mdhText(.caption).foregroundStyle(MDHColor.inkMuted)
                    }
                    VStack(alignment: .leading, spacing: MDHSpacing.space3) {
                        SectionHeading("Collection")
                        FlowLayout(spacing: MDHSpacing.space2) {
                            ForEach(HadithCollection.allCases, id: \.self) { c in
                                FilterChip(label: Text(verbatim: c.label(model.interfaceLanguage)),
                                           isOn: search.collections.contains(c)) { toggle(&search.collections, c) }
                            }
                        }
                    }
                    if search.hasFilters {
                        Button("Clear filters") { search.clearFilters() }.buttonStyle(QuietButtonStyle())
                    }
                }
                .padding(MDHSpacing.space4)
            }
            .background(MDHColor.paper)
            .navigationTitle(Text("Filters"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }

    private func toggle<T: Hashable>(_ set: inout Set<T>, _ value: T) {
        if set.contains(value) { set.remove(value) } else { set.insert(value) }
    }
}

/// A selectable chip (DESIGN.md 7, FilterChip). Selection is also announced, not shown by colour alone.
struct FilterChip: View {
    let label: Text
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: MDHSpacing.space1) {
                label.mdhText(.label, latinTracking: false)
                if isOn { Image(systemName: "checkmark").font(.caption.weight(.semibold)).accessibilityHidden(true) }
            }
            .foregroundStyle(isOn ? MDHColor.onLapis : MDHColor.ink)
            .padding(.horizontal, MDHSpacing.space3)
            .frame(minHeight: 36)
            .background(isOn ? MDHColor.lapis : MDHColor.surface, in: Capsule())
            .overlay(Capsule().strokeBorder(isOn ? MDHColor.lapis : MDHColor.edge))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

extension GradeClass {
    var label: LocalizedStringKey {
        switch self {
        case .authentic: "Authentic"
        case .good: "Good"
        case .detailed: "Detailed"
        }
    }
}
