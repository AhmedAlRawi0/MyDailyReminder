// Draws the app icon (DESIGN.md 10): the dara, a gold ring and dot, on solid lapis. No lettering.
//     swift scripts/design/make_icon.swift
// Writes App/Assets.xcassets/AppIcon.appiconset/AppIcon.png (1024 × 1024, no alpha) and the 512 × 512 Play icon.
import AppKit
import CoreGraphics

func color(_ hex: String) -> CGColor {
    let v = UInt32(hex.dropFirst(), radix: 16)!
    return CGColor(srgbRed: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255,
                   blue: CGFloat(v & 0xFF) / 255, alpha: 1)
}

// From design/tokens.json: lapis (Day) as the ground; gold (Night) so the mark reads at 4.7:1 on lapis.
let lapis = color("#233f8f"), gold = color("#d6b25b")

func icon(size: Int) -> Data {
    let s = CGFloat(size)
    let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    ctx.setFillColor(lapis)
    ctx.fill(CGRect(x: 0, y: 0, width: s, height: s))
    let ring = s * 0.44, stroke = ring * 0.1, dot = ring * 0.3
    ctx.setStrokeColor(gold)
    ctx.setLineWidth(stroke)
    ctx.strokeEllipse(in: CGRect(x: (s - ring) / 2 + stroke / 2, y: (s - ring) / 2 + stroke / 2,
                                 width: ring - stroke, height: ring - stroke))
    ctx.setFillColor(gold)
    ctx.fillEllipse(in: CGRect(x: (s - dot) / 2, y: (s - dot) / 2, width: dot, height: dot))
    let rep = NSBitmapImageRep(cgImage: ctx.makeImage()!)
    return rep.representation(using: .png, properties: [:])!
}

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let set = root.appendingPathComponent("App/Assets.xcassets/AppIcon.appiconset")
try FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)
try icon(size: 1024).write(to: set.appendingPathComponent("AppIcon.png"))
try """
{
  "images" : [ { "filename" : "AppIcon.png", "idiom" : "universal", "platform" : "ios", "size" : "1024x1024" } ],
  "info" : { "author" : "xcode", "version" : 1 }
}
""".write(to: set.appendingPathComponent("Contents.json"), atomically: true, encoding: .utf8)
try """
{ "info" : { "author" : "xcode", "version" : 1 } }
""".write(to: root.appendingPathComponent("App/Assets.xcassets/Contents.json"), atomically: true, encoding: .utf8)
let play = root.appendingPathComponent("fastlane/android/graphics")
try FileManager.default.createDirectory(at: play, withIntermediateDirectories: true)
try icon(size: 512).write(to: play.appendingPathComponent("icon-512.png"))
print("wrote AppIcon.png (1024) and fastlane/android/graphics/icon-512.png")
