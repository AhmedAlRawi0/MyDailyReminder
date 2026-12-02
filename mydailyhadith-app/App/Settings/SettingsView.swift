import HadithCore
import SwiftUI

/// Settings (SPEC 5.8): language, reading, appearance, the daily reminder, the widget, and About.
struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL

    var body: some View {
        List {
            Section {
                Text("Settings")
                    .mdhText(.display)
                    .foregroundStyle(MDHColor.ink)
                    .accessibilityAddTraits(.isHeader)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: MDHSpacing.space4, leading: 0, bottom: 0, trailing: 0))
            }

            Section {
                HStack {
                    Text("Language").mdhText(.body)
                    Spacer()
                    Text(verbatim: model.interfaceLanguage.nativeName).mdhText(.body).foregroundStyle(MDHColor.inkMuted)
                }
                Button("Change language") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
            } footer: {
                Text("Choose the app language in Settings. MyDailyHadith is in English, French and Arabic.")
                    .mdhText(.caption)
            }

            Section {
                if model.interfaceLanguage != .ar {
                    Toggle(isOn: Binding(get: { model.settings.showArabic }, set: { v in model.updateSettings { $0.showArabic = v } })) {
                        Text("Show the Arabic").mdhText(.body)
                    }
                    .tint(MDHColor.lapis)
                    Toggle(isOn: Binding(get: { model.settings.translatedHadithsOnly },
                                         set: { v in model.updateSettings { $0.translatedHadithsOnly = v } })) {
                        Text("Translated hadiths only").mdhText(.body)
                    }
                    .tint(MDHColor.lapis)
                }
                Stepper(value: Binding(get: { model.settings.textScale }, set: { v in model.updateSettings { $0.textScale = v } }),
                        in: Settings.textScaleRange, step: Settings.textScaleStep) {
                    Text("Text size \(model.settings.textScale, format: .percent.precision(.fractionLength(0)))").mdhText(.body)
                }
            } header: { Text("Reading").mdhText(.label) } footer: {
                if model.interfaceLanguage != .ar {
                    Text("Search and topics only show hadiths translated into your app language when this is on.")
                        .mdhText(.caption)
                }
            }

            Section {
                Picker(selection: Binding(get: { model.settings.appearance }, set: { v in model.updateSettings { $0.appearance = v } })) {
                    Text("System").tag(Settings.Appearance.system)
                    Text("Day").tag(Settings.Appearance.day)
                    Text("Night").tag(Settings.Appearance.night)
                } label: { Text("Appearance") }
                .pickerStyle(.segmented)
            } header: { Text("Appearance").mdhText(.label) }

            Section {
                ReminderControls()
            } header: { Text("Daily reminder").mdhText(.label) } footer: {
                Text("A notification at this time each day with the day's hadith.").mdhText(.caption)
            }

            Section {
                NavigationLink { WidgetHelpView() } label: { Text("Add the widget").mdhText(.body) }
                NavigationLink { AboutView() } label: { Text("About MyDailyHadith").mdhText(.body) }
            }
        }
        .scrollContentBackground(.hidden)
        .background(MDHColor.paper)
        .toolbar(.hidden, for: .navigationBar)
    }
}

extension ContentLanguage {
    /// Each language named in itself, as the language switch shows it (DESIGN.md 7).
    var nativeName: String {
        switch self {
        case .ar: "العربية"
        case .en: "English"
        case .fr: "Français"
        }
    }
}

/// How to add the widgets: plain steps, no screenshots.
struct WidgetHelpView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MDHSpacing.space5) {
                Text("Add the widget").mdhText(.display).foregroundStyle(MDHColor.ink).accessibilityAddTraits(.isHeader)
                step("Home Screen", "Touch and hold an empty area of the Home Screen, tap Edit, then Add Widget. Search for MyDailyHadith, choose a size, and tap Add Widget.")
                step("Lock Screen", "Touch and hold the Lock Screen, tap Customize, then Lock Screen. Tap the area under the clock and choose MyDailyHadith.")
                Text("The widget shows a new hadith each day. Each size shows only hadiths whose titles fit it whole, so sizes may show different hadiths. Tap the widget to read the hadith in full.")
                    .mdhText(.body).foregroundStyle(MDHColor.inkMuted)
            }
            .padding(MDHSpacing.space4)
            .frame(maxWidth: 640, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .background(MDHColor.paper)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func step(_ title: LocalizedStringKey, _ text: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: MDHSpacing.space2) {
            SectionHeading(title)
            Text(text).mdhText(.body).foregroundStyle(MDHColor.ink)
        }
    }
}
