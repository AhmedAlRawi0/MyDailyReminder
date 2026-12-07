import CoreGraphics
import Foundation
import zlib

// Eight ink levels and eight levels for the printed edition's green details.
let ink: [(UInt8, UInt8, UInt8)] = (0..<8).map {
    let level = UInt8(($0 * 255 + 3) / 7)
    return (level, level, level)
}
let green: [(UInt8, UInt8, UInt8)] = [
    (18, 32, 20), (46, 67, 50), (83, 111, 88), (116, 144, 120),
    (148, 180, 152), (185, 217, 190), (211, 232, 213), (235, 246, 236),
]
let palette = ink + green

// The publisher uses the same paper size for every leaf. The art box can
// extend toward the outer margin to include a marker, without changing the sheet.
let sheet = CGRect(x: 0, y: 0, width: 382.677, height: 547.086)
let rasterWidth = 1300
let pixelsPerPoint = CGFloat(rasterWidth) / sheet.width
let rasterHeight = Int(ceil(sheet.height * pixelsPerPoint))

func bigEndian(_ value: UInt32) -> Data {
    var bytes = value.bigEndian
    return withUnsafeBytes(of: &bytes) { Data($0) }
}

func pngChunk(_ name: String, _ bytes: Data) -> Data {
    var payload = Data(name.utf8)
    payload.append(bytes)
    let sum = payload.withUnsafeBytes {
        crc32(0, $0.bindMemory(to: UInt8.self).baseAddress, UInt32(payload.count))
    }
    var chunk = bigEndian(UInt32(bytes.count))
    chunk.append(payload)
    chunk.append(bigEndian(UInt32(sum)))
    return chunk
}

func encodePage(_ context: CGContext, width: Int, height: Int) -> Data? {
    guard let pixels = context.data?.assumingMemoryBound(to: UInt8.self) else { return nil }
    let stride = width / 2 + 1
    var scanlines = [UInt8](repeating: 0, count: height * stride)
    for row in 0..<height {
        let rowStart = row * context.bytesPerRow
        for column in 0..<width {
            let pixel = rowStart + 4 * column
            let red = Int(pixels[pixel]), g = Int(pixels[pixel + 1]), blue = Int(pixels[pixel + 2])
            let index: Int
            if abs(g - red) <= 4 && abs(g - blue) <= 4 {
                index = (red * 7 + 127) / 255
            } else {
                var best = Int.max
                var closest = 0
                for (i, rgb) in palette.enumerated() {
                    let dr = red - Int(rgb.0), dg = g - Int(rgb.1), db = blue - Int(rgb.2)
                    let distance = dr * dr + dg * dg + db * db
                    if distance < best { best = distance; closest = i }
                }
                index = closest
            }
            let offset = row * stride + 1 + column / 2
            scanlines[offset] |= UInt8(index) << (column.isMultiple(of: 2) ? 4 : 0)
        }
    }

    var length = compressBound(UInt(scanlines.count))
    var compressed = [UInt8](repeating: 0, count: Int(length))
    guard compress2(&compressed, &length, scanlines, UInt(scanlines.count), Z_BEST_COMPRESSION) == Z_OK else { return nil }
    var header = bigEndian(UInt32(width))
    header.append(bigEndian(UInt32(height)))
    header.append(contentsOf: [4, 3, 0, 0, 0])
    var png = Data([137, 80, 78, 71, 13, 10, 26, 10])
    png.append(pngChunk("IHDR", header))
    png.append(pngChunk("PLTE", Data(palette.flatMap { [$0.0, $0.1, $0.2] })))
    png.append(pngChunk("IDAT", Data(compressed.prefix(Int(length)))))
    png.append(pngChunk("IEND", Data()))
    return png
}

// Read single-page Illustrator PDF streams, length-prefixed in big endian.
let input = FileHandle.standardInput
let output = FileHandle.standardOutput

func readExactly(_ count: Int) throws -> Data {
    var data = Data()
    while data.count < count {
        guard let chunk = try input.read(upToCount: count - data.count), !chunk.isEmpty else { break }
        data.append(chunk)
    }
    return data
}

func render(_ source: Data) -> Data? {
    guard let provider = CGDataProvider(data: source as CFData),
          let pdf = CGPDFDocument(provider), pdf.numberOfPages == 1, let page = pdf.page(at: 1) else { return nil }
    let artwork = page.getBoxRect(.artBox)
    guard page.rotationAngle == 0, page.getBoxRect(.mediaBox) == sheet,
          !artwork.isEmpty, sheet.contains(artwork) else { return nil }
    let target = CGRect(x: 0, y: 0, width: rasterWidth, height: rasterHeight)
    guard let space = CGColorSpace(name: CGColorSpace.sRGB),
          let context = CGContext(data: nil, width: rasterWidth, height: rasterHeight, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: space, bitmapInfo: CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
    context.setFillColor(gray: 1, alpha: 1)
    context.fill(target)
    context.scaleBy(x: pixelsPerPoint, y: pixelsPerPoint)
    context.clip(to: artwork)
    context.drawPDFPage(page)
    return encodePage(context, width: rasterWidth, height: rasterHeight)
}

while true {
    let header = try readExactly(4)
    if header.isEmpty { break }
    guard header.count == 4 else { exit(1) }
    let length = header.reduce(0) { ($0 << 8) | Int($1) }
    guard length > 0, length < 10_000_000 else { exit(1) }
    let source = try readExactly(length)
    guard source.count == length, let png = render(source) else { exit(1) }
    var size = UInt32(png.count).bigEndian
    try output.write(contentsOf: withUnsafeBytes(of: &size) { Data($0) })
    try output.write(contentsOf: png)
}
