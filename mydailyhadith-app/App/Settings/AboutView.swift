import HadithCore
import SwiftUI

/// About (SPEC 5.8): what the app is, the source and its notice, the team, privacy, fonts and versions.
struct AboutView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MDHSpacing.space6) {
                VStack(alignment: .leading, spacing: MDHSpacing.space3) {
                    HStack(spacing: MDHSpacing.space2) {
                        DaraMark()
                        Text("MyDailyHadith").mdhText(.display).foregroundStyle(MDHColor.ink).accessibilityAddTraits(.isHeader)
                    }
                    Text("A hadith every day, and the whole collection when you need evidence. Every hadith is shown exactly as HadeethEnc.com published it, with its grade and source. Free, with no ads and no account.")
                        .mdhText(.body).foregroundStyle(MDHColor.ink)
                }

                section("Source") {
                    Text("The hadiths, translations, explanations, benefits, grades and sources come from HadeethEnc.com, the Encyclopedia of Translated Prophetic Hadiths, and are shown without modification.")
                        .mdhText(.body)
                    Link(destination: URL(string: "https://hadeethenc.com")!) { Text(verbatim: "HadeethEnc.com") }
                        .buttonStyle(QuietButtonStyle())
                    ForEach(["ar", "en", "fr"], id: \.self) { lang in
                        if let version = model.sourceMeta("source.\(lang).version"), let updated = model.sourceMeta("source.\(lang).updated") {
                            Group {
                                switch lang {
                                case "ar": Text("Arabic data \(version), updated \(updated)")
                                case "en": Text("English data \(version), updated \(updated)")
                                default: Text("French data \(version), updated \(updated)")
                                }
                            }
                                .mdhText(.caption).foregroundStyle(MDHColor.inkMuted)
                        }
                    }
                    DisclosureGroup {
                        VStack(alignment: .leading, spacing: MDHSpacing.space3) {
                            ForEach(["ar", "en", "fr"], id: \.self) { lang in
                                if let header = model.sourceMeta("source.\(lang).header") {
                                    Text(verbatim: header).font(.system(.caption, design: .monospaced))
                                        .foregroundStyle(MDHColor.inkMuted).textSelection(.enabled)
                                }
                            }
                        }
                        .padding(.top, MDHSpacing.space2)
                    } label: { Text("HadeethEnc's notice").mdhText(.body) }
                    .tint(MDHColor.lapis)
                }

                section("Made with the MyDailyReminder team") {
                    Text("MyDailyHadith comes from the team behind MyDailyReminder, which shares a daily verse and hadith by email and on the web.")
                        .mdhText(.body)
                    Link(destination: URL(string: "https://mydailyreminder.ca")!) { Text(verbatim: "mydailyreminder.ca") }
                        .buttonStyle(QuietButtonStyle())
                }

                section("Privacy") {
                    Text("MyDailyHadith collects no data. It makes no network requests and has no account, analytics or ads. Your saved hadiths, notes and settings stay on this device; deleting the app deletes them.")
                        .mdhText(.body)
                }

                section("Fonts") {
                    ForEach([("Amiri", "Amiri-OFL"), ("Literata", "Literata-OFL"), ("Readex Pro", "ReadexPro-OFL")], id: \.0) { name, file in
                        NavigationLink { LicenceView(name: name, file: file) } label: {
                            HStack {
                                Text(verbatim: name).mdhText(.body)
                                Spacer()
                                Text("SIL Open Font License").mdhText(.caption).foregroundStyle(MDHColor.inkMuted)
                                Image(systemName: "chevron.forward").font(.footnote).foregroundStyle(MDHColor.inkMuted)
                            }
                            .frame(minHeight: MDHSize.targetMin)
                        }
                        .buttonStyle(.plain)
                    }
                    Text("The app icon is set in Aref Ruqaa, also under the SIL Open Font License.").mdhText(.caption).foregroundStyle(MDHColor.inkMuted)
                }

                Text("Version \(model.appVersion)").mdhText(.caption).foregroundStyle(MDHColor.inkMuted)
            }
            .foregroundStyle(MDHColor.ink)
            .padding(MDHSpacing.space4)
            .frame(maxWidth: 640, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .background(MDHColor.paper)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func section<Content: View>(_ title: LocalizedStringKey, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: MDHSpacing.space3) {
            SectionHeading(title)
            content()
        }
    }
}

/// A font licence, as bundled with the app.
struct LicenceView: View {
    let name: String
    let file: String

    var body: some View {
        ScrollView {
            Text(verbatim: (Bundle.main.url(forResource: file, withExtension: "txt")).flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? "")
                .font(.system(.footnote, design: .monospaced))
                .foregroundStyle(MDHColor.ink)
                .textSelection(.enabled)
                .padding(MDHSpacing.space4)
                .environment(\.layoutDirection, .leftToRight)
        }
        .background(MDHColor.paper)
        .navigationTitle(Text(verbatim: name))
        .navigationBarTitleDisplayMode(.inline)
    }
}
