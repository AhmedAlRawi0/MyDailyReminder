import Foundation
import HadithCore
import Testing
import UIKit
@testable import MyDailyHadith

@MainActor
struct SavedAndShareTests {
    let model = AppModel(interfaceLanguage: .en)

    @Test func copyIsTheSourceTextWithItsReference() throws {
        let r = try #require(model.hadith(5346))
        let text = model.referenceText(for: r)
        #expect(text.hasPrefix(r.arabic!.hadithText + "\n\n" + r.fields[.en]!.hadithText + "\n\n"))
        #expect(text.contains(DisplayText.unwrapped(r.fields[.en]!.grade) + " — " + DisplayText.unwrapped(r.fields[.en]!.takhrij)))
        #expect(text.hasSuffix("HadeethEnc.com: " + r.fields[.en]!.link!))
    }

    @Test func shortHadithSharesAsImageAtFullSize() throws {
        let r = try #require(model.hadith(5346))
        #expect(model.shareImageScale(for: r) == 1.0)
        let image = try #require(ShareCard.render(record: r, app: model, scale: 1.0, pixelScale: 3))
        #expect(image.size.width * image.scale == 1080)
        #expect(image.size.height <= ShareImageRule.maxHeight && image.size.height >= ShareImageRule.minHeight)
    }

    @Test func longHadithIsNotOfferedAsImage() throws {
        // The longest hadith text in the source cannot fit any share image whole.
        let ids = model.dailyPick.order
        let longest = try #require(ids.compactMap { model.hadith($0) }.max { ($0.fields[.en]?.hadithText.count ?? 0) < ($1.fields[.en]?.hadithText.count ?? 0) })
        #expect(model.shareImageScale(for: longest) == nil)
    }

    @Test(arguments: ContentLanguage.allCases)
    func arabicOnlyHadithCanBeOpenedSavedCopiedAndShared(_ language: ContentLanguage) throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let settings = SettingsStore(directory: directory)
        let saved = SavedStore(directory: directory)
        let app = AppModel(interfaceLanguage: language, settingsStore: settings, savedStore: saved)
        let record = try #require(app.hadith(3057))
        let arabic = try #require(record.arabic)
        app.updateSaved { $0.save(record.id) }
        for translatedOnly in [true, false] {
            app.updateSettings {
                $0.translatedHadithsOnly = translatedOnly
                $0.showArabic = false
            }
            #expect(saved.load().isSaved(record.id))
            #expect(app.route(toHadith: record.id) == .reader(ReaderRoute(ids: [record.id], index: 0)))
            #expect(record.showsArabic(for: language, preference: app.showsArabic))
            #expect(!app.dailyPick.order.contains(record.id))
            let copy = app.referenceText(for: record)
            #expect(copy.hasPrefix(arabic.hadithText + "\n\n"))
            #expect(copy.hasSuffix(try #require(arabic.link)))
            let scale = try #require(app.shareImageScale(for: record))
            #expect(ShareCard.render(record: record, app: app, scale: scale, pixelScale: 3) != nil)
        }
    }

    @Test func savedPersistsInTheAppGroup() throws {
        let before = model.saved
        defer { model.updateSaved { $0 = before } }
        model.updateSaved { $0.save(5346) }
        #expect(SavedStore(directory: AppGroup.directory).load().isSaved(5346))
    }
}
