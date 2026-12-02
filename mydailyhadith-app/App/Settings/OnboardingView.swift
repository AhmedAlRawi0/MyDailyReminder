import HadithCore
import SwiftUI

/// The one-screen welcome (SPEC 5.8): today's hadith, the language, the reminder, and the widget. "Start" skips anything left.
struct OnboardingView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MDHSpacing.space5) {
                VStack(alignment: .leading, spacing: MDHSpacing.space3) {
                    DaraMark()
                    Text(verbatim: "MyDailyHadith").mdhText(.display).foregroundStyle(MDHColor.ink).accessibilityAddTraits(.isHeader)
                    Text("A hadith every day, and the whole collection when you need evidence. Every hadith exactly as HadeethEnc.com published it, with its source.")
                        .mdhText(.body).foregroundStyle(MDHColor.ink)
                }
                .padding(.top, MDHSpacing.space6)

                if let id = model.dailyPick.hadithID(dayNumber: model.dayNumber), let record = model.hadith(id) {
                    VStack(alignment: .leading, spacing: MDHSpacing.space3) {
                        Text("Today's hadith").mdhText(.label).foregroundStyle(MDHColor.inkMuted)
                        if let t = record.translation(for: model.interfaceLanguage) {
                            SourceText(t.fields.title, language: t.language).mdhText(.hadithCompact).foregroundStyle(MDHColor.ink)
                        }
                        if model.showsArabic, let a = record.arabic {
                            ArabicText(a.title, style: .hadithArCompact)
                        }
                    }
                    .padding(MDHSpacing.space4)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(MDHColor.surface, in: RoundedRectangle(cornerRadius: MDHRadius.radiusMd, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: MDHRadius.radiusMd, style: .continuous).strokeBorder(MDHColor.hairline))
                }

                group("Language") {
                    HStack {
                        Text(verbatim: model.interfaceLanguage.nativeName).mdhText(.body)
                        Spacer()
                        Button("Change") { if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) } }
                            .buttonStyle(QuietButtonStyle())
                    }
                }

                group("Daily reminder") { ReminderControls() }

                group("Widget") {
                    Text("Add MyDailyHadith to your Home Screen or Lock Screen to see the day's hadith there. Settings explains how.")
                        .mdhText(.body)
                }

                Button { model.updateSettings { $0.onboardingCompleted = true } } label: { Text("Start") }
                    .buttonStyle(PrimaryButtonStyle())
                    .padding(.top, MDHSpacing.space3)
            }
            .foregroundStyle(MDHColor.ink)
            .padding(.horizontal, MDHSpacing.space4)
            .padding(.bottom, MDHSpacing.space6)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .background(MDHColor.paper)
    }

    private func group<Content: View>(_ title: LocalizedStringKey, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: MDHSpacing.space2) {
            Text(title).mdhText(.label).foregroundStyle(MDHColor.inkMuted)
            content()
        }
    }
}

/// Primary button (DESIGN.md 7): lapis capsule, on-lapis text, full width. One per screen.
struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .mdhText(.headline)
            .foregroundStyle(MDHColor.onLapis)
            .frame(maxWidth: .infinity, minHeight: MDHSize.buttonHeight)
            .background(MDHColor.lapis, in: Capsule())
            .opacity(configuration.isPressed ? 0.85 : 1)
            .contentShape(Capsule())
    }
}
