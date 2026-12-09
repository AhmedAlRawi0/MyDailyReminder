import Foundation
import SwiftUI
import zlib

/// The King Fahd Complex artwork in the coordinates of the Quran.ws SVG viewBox.
struct QuranVectorPage {
    static let width: CGFloat = 345
    static let height: CGFloat = 550

    struct Region {
        let ayah: Int
        let bounds: CGRect

        func distanceSquared(to point: CGPoint) -> CGFloat {
            let x = max(bounds.minX - point.x, 0, point.x - bounds.maxX)
            let y = max(bounds.minY - point.y, 0, point.y - bounds.maxY)
            return x * x + y * y
        }
    }

    let paths: [Path]
    let regions: [Region]

    func ayah(at point: CGPoint) -> Int? {
        regions.min { first, second in
            let a = first.distanceSquared(to: point)
            let b = second.distanceSquared(to: point)
            if a != b { return a < b }
            return abs(first.bounds.midY - point.y) < abs(second.bounds.midY - point.y)
        }.flatMap { $0.distanceSquared(to: point) <= 36 ? $0.ayah : nil }
    }
}

@MainActor
final class QuranVectorStore {
    private static let pageCount = 604
    private static let magic = Data("MDHVEC01".utf8)
    private static let headerSize = magic.count + (pageCount + 1) * 4

    private final class Leaf {
        let artwork: QuranVectorPage

        init(_ artwork: QuranVectorPage) { self.artwork = artwork }
    }

    private let data: Data
    private let offsets: [Int]
    private let cache = NSCache<NSNumber, Leaf>()

    init(url: URL) throws {
        data = try Data(contentsOf: url, options: .mappedIfSafe)
        guard data.count >= Self.headerSize, data.prefix(Self.magic.count) == Self.magic else {
            throw QuranVectorError.invalidPack
        }
        offsets = try data.withUnsafeBytes { bytes in
            var input = QuranVectorInput(bytes: bytes, offset: Self.magic.count)
            return try (0...Self.pageCount).map { _ in try input.integer(4) }
        }
        guard offsets.first == 0, offsets.last == data.count - Self.headerSize,
              zip(offsets, offsets.dropFirst()).allSatisfy({ next in next.1 - next.0 > 4 }) else {
            throw QuranVectorError.invalidPack
        }
        cache.countLimit = 8
    }

    func page(_ index: Int) throws -> QuranVectorPage {
        guard (0..<Self.pageCount).contains(index) else { throw QuranVectorError.invalidPack }
        let key = NSNumber(value: index)
        if let leaf = cache.object(forKey: key) { return leaf.artwork }
        let start = Self.headerSize + offsets[index]
        let end = Self.headerSize + offsets[index + 1]
        let artwork = try data.withUnsafeBytes { bytes in
            var input = QuranVectorInput(bytes: bytes, offset: start)
            let length = try input.integer(4)
            guard (1...2_000_000).contains(length) else { throw QuranVectorError.invalidPack }
            var body = Data(count: length)
            var size = UInt(length)
            let result = body.withUnsafeMutableBytes { (destination: UnsafeMutableRawBufferPointer) in
                uncompress(destination.bindMemory(to: UInt8.self).baseAddress, &size,
                           bytes.bindMemory(to: UInt8.self).baseAddress?.advanced(by: input.offset),
                           UInt(end - input.offset))
            }
            guard result == Z_OK, size == length else { throw QuranVectorError.invalidPack }
            return try body.withUnsafeBytes { bodyBytes in
                var input = QuranVectorInput(bytes: bodyBytes)
                return try input.page()
            }
        }
        cache.setObject(Leaf(artwork), forKey: key)
        return artwork
    }
}

private enum QuranVectorError: Error { case invalidPack }

private struct QuranVectorInput {
    let bytes: UnsafeRawBufferPointer
    var offset = 0

    mutating func integer(_ count: Int) throws -> Int {
        guard offset + count <= bytes.count else { throw QuranVectorError.invalidPack }
        var value = 0
        for _ in 0..<count {
            value = (value << 8) | Int(bytes[offset])
            offset += 1
        }
        return value
    }

    mutating func delta() throws -> Int {
        var value = 0
        for shift in stride(from: 0, through: 21, by: 7) {
            let byte = try integer(1)
            value |= (byte & 127) << shift
            if byte < 128 { return (value >> 1) ^ -(value & 1) }
        }
        throw QuranVectorError.invalidPack
    }

    mutating func page() throws -> QuranVectorPage {
        let count = try integer(2)
        let pathCount = try integer(2)
        let regions = try (0..<count).map { _ in
            let ayah = try integer(2)
            let left = try CGFloat(integer(2)) / 100
            let top = try CGFloat(integer(2)) / 100
            let right = try CGFloat(integer(2)) / 100
            let bottom = try CGFloat(integer(2)) / 100
            return QuranVectorPage.Region(ayah: ayah, bounds: CGRect(x: left, y: top,
                                                                    width: right - left, height: bottom - top))
        }
        let paths = try (0..<pathCount).map { _ in try path() }
        guard !regions.isEmpty, !paths.isEmpty, offset == bytes.count else { throw QuranVectorError.invalidPack }
        return QuranVectorPage(paths: paths, regions: regions)
    }

    private mutating func path() throws -> Path {
        let commands = try integer(4)
        guard commands > 0, commands <= bytes.count - offset else { throw QuranVectorError.invalidPack }
        var path = Path()
        var x = 0
        var y = 0
        func point() throws -> CGPoint {
            x += try delta()
            y += try delta()
            return CGPoint(x: CGFloat(x) / 1000, y: CGFloat(y) / 1000)
        }
        for _ in 0..<commands {
            switch try integer(1) {
            case 0: path.move(to: try point())
            case 1: path.addLine(to: try point())
            case 2:
                let control = try point()
                path.addQuadCurve(to: try point(), control: control)
            case 3:
                let a = try point()
                let b = try point()
                path.addCurve(to: try point(), control1: a, control2: b)
            case 4: path.closeSubpath()
            default: throw QuranVectorError.invalidPack
            }
        }
        return path
    }
}
