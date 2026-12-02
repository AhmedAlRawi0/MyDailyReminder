// Draws the app icon (DESIGN.md 10): the word حديث in Ruqʿah calligraphy (Aref Ruqaa Bold,
// SIL Open Font License, in scripts/design/fonts), gold on solid lapis.
//     swift scripts/design/make_icon.swift
// Writes App/Assets.xcassets/AppIcon.appiconset/AppIcon.png (1024 × 1024, no alpha) and the 512 × 512 Play icon.
import AppKit
import CoreGraphics
import CoreText

func color(_ hex: String) -> CGColor {
    let v = UInt32(hex.dropFirst(), radix: 16)!
    return CGColor(srgbRed: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255,
                   blue: CGFloat(v & 0xFF) / 255, alpha: 1)
}

// From design/tokens.json: lapis (Day) as the ground; gold (Night) so the word reads at 4.7:1 on lapis.
let lapis = color("#233f8f"), gold = color("#d6b25b")
let word = "حديث"
let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
CTFontManagerRegisterFontsForURL(root.appendingPathComponent("scripts/design/fonts/ArefRuqaa-Bold.ttf") as CFURL, .process, nil)

func icon(size: Int, transparent: Bool = false, monochrome: Bool = false) -> Data {
    let s = CGFloat(size)
    let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: (transparent ? CGImageAlphaInfo.premultipliedLast : .noneSkipLast).rawValue)!
    if !transparent {
        ctx.setFillColor(lapis)
        ctx.fill(CGRect(x: 0, y: 0, width: s, height: s))
    }
    func line(_ points: CGFloat) -> CTLine {
        let font = CTFontCreateWithName("ArefRuqaa-Bold" as CFString, points, nil)
        precondition(CTFontCopyPostScriptName(font) as String == "ArefRuqaa-Bold", "Aref Ruqaa Bold is not loaded")
        return CTLineCreateWithAttributedString(NSAttributedString(string: word, attributes: [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): monochrome ? CGColor(gray: 1, alpha: 1) : gold]))
    }
    // Size the word by its ink: 64% of the icon's width or 50% of its height, centred optically.
    var bounds = CTLineGetImageBounds(line(100), ctx)
    let scale: CGFloat = transparent ? 66.0 / 108 : 1
    let points = 100 * scale * min(s * 0.64 / bounds.width, s * 0.5 / bounds.height)
    let l = line(points)
    bounds = CTLineGetImageBounds(l, ctx)
    ctx.textPosition = CGPoint(x: (s - bounds.width) / 2 - bounds.minX, y: (s - bounds.height) / 2 - bounds.minY)
    CTLineDraw(l, ctx)
    return NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])!
}

let set = root.appendingPathComponent("App/Assets.xcassets/AppIcon.appiconset")
try FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)
try icon(size: 1024).write(to: set.appendingPathComponent("AppIcon.png"))
let play = root.appendingPathComponent("fastlane/android/graphics")
try FileManager.default.createDirectory(at: play, withIntermediateDirectories: true)
try icon(size: 512).write(to: play.appendingPathComponent("icon-512.png"))
print("wrote AppIcon.png (1024) and fastlane/android/graphics/icon-512.png")

let android = root.appendingPathComponent("android/app/src/main/res/mipmap-nodpi")
try FileManager.default.createDirectory(at: android, withIntermediateDirectories: true)
try icon(size: 432, transparent: true).write(to: android.appendingPathComponent("ic_launcher_foreground.png"))
try icon(size: 432, transparent: true, monochrome: true).write(to: android.appendingPathComponent("ic_launcher_monochrome.png"))
