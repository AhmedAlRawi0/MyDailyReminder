import Foundation
import HadithCore

enum QuranAssets {
    static let edition: QuranEdition? = {
        guard let url = Bundle.main.url(forResource: "quran", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(QuranEdition.self, from: data)
    }()

    private static let printed: (Data, [Int])? = {
        guard let edition, let url = Bundle.main.url(forResource: "madani", withExtension: "mushaf"),
              let data = try? Data(contentsOf: url, options: .mappedIfSafe) else { return nil }
        let count = edition.pages.count + 1
        let header = count * MemoryLayout<UInt32>.size
        guard data.count >= header else { return nil }
        let offsets = data.withUnsafeBytes { bytes in
            (0..<count).map { index in
                header + Int(bytes.loadUnaligned(fromByteOffset: index * 4, as: UInt32.self).bigEndian)
            }
        }
        guard offsets.first == header, offsets.last == data.count,
              zip(offsets, offsets.dropFirst()).allSatisfy({ $0 < $1 }) else { return nil }
        return (data, offsets)
    }()

    static func pageImage(_ page: Int) -> Data? {
        guard let (data, offsets) = printed, (0..<offsets.count - 1).contains(page) else { return nil }
        return data.subdata(in: offsets[page]..<offsets[page + 1])
    }
}
