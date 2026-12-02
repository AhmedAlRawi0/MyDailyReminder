import Foundation

/// The user's own content (SPEC 5.4): saved hadiths, folders and private notes. Kept apart from
/// the hadith data; a hadith is referenced by its HadeethEnc number only.
public struct SavedLibrary: Codable, Equatable, Sendable {
    public struct Item: Codable, Equatable, Sendable {
        public let hadithID: Int
        public let savedAt: Date
        public var note: String
    }

    public struct Folder: Codable, Equatable, Sendable, Identifiable {
        public let id: UUID
        public var name: String
        public var hadithIDs: [Int]
    }

    public static let maxNoteLength = 2000
    public static let maxFolderNameLength = 60

    /// Newest first.
    public private(set) var items: [Item] = []
    /// In the user's order.
    public private(set) var folders: [Folder] = []

    public init() {}

    public func isSaved(_ id: Int) -> Bool { items.contains { $0.hadithID == id } }

    public func note(for id: Int) -> String { items.first { $0.hadithID == id }?.note ?? "" }

    public func folders(containing id: Int) -> [Folder] { folders.filter { $0.hadithIDs.contains(id) } }

    public mutating func save(_ id: Int, at date: Date = .now) {
        guard !isSaved(id) else { return }
        items.insert(Item(hadithID: id, savedAt: date, note: ""), at: 0)
    }

    /// Removes it from Saved, from every folder, and drops its note.
    public mutating func unsave(_ id: Int) {
        items.removeAll { $0.hadithID == id }
        for i in folders.indices { folders[i].hadithIDs.removeAll { $0 == id } }
    }

    public mutating func toggle(_ id: Int, at date: Date = .now) {
        if isSaved(id) { unsave(id) } else { save(id, at: date) }
    }

    /// Notes belong to saved hadiths: writing one saves the hadith. Trimmed of outer whitespace and capped.
    public mutating func setNote(_ note: String, for id: Int, at date: Date = .now) {
        let trimmed = String(note.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.maxNoteLength))
        if !isSaved(id) {
            guard !trimmed.isEmpty else { return }
            save(id, at: date)
        }
        if let i = items.firstIndex(where: { $0.hadithID == id }) { items[i].note = trimmed }
    }

    /// Returns the new folder's id, or nil for an empty name.
    @discardableResult
    public mutating func createFolder(named name: String, id: UUID = UUID()) -> UUID? {
        guard let clean = Self.cleanName(name) else { return nil }
        folders.append(Folder(id: id, name: clean, hadithIDs: []))
        return id
    }

    public mutating func renameFolder(_ id: UUID, to name: String) {
        guard let clean = Self.cleanName(name), let i = folders.firstIndex(where: { $0.id == id }) else { return }
        folders[i].name = clean
    }

    /// Deleting a folder keeps its hadiths in Saved (SPEC 5.4).
    public mutating func deleteFolder(_ id: UUID) { folders.removeAll { $0.id == id } }

    public mutating func moveFolders(fromOffsets source: IndexSet, toOffset destination: Int) {
        let moving = source.sorted().map { folders[$0] }
        var rest = folders.enumerated().filter { !source.contains($0.offset) }.map(\.element)
        let insertAt = destination - source.filter { $0 < destination }.count
        rest.insert(contentsOf: moving, at: max(0, min(insertAt, rest.count)))
        folders = rest
    }

    /// Filing a hadith in a folder saves it; taking it out leaves it saved.
    public mutating func setHadith(_ id: Int, inFolder folderID: UUID, _ included: Bool, at date: Date = .now) {
        guard let i = folders.firstIndex(where: { $0.id == folderID }) else { return }
        if included {
            save(id, at: date)
            if !folders[i].hadithIDs.contains(id) { folders[i].hadithIDs.insert(id, at: 0) }
        } else {
            folders[i].hadithIDs.removeAll { $0 == id }
        }
    }

    static func cleanName(_ name: String) -> String? {
        let clean = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(maxFolderNameLength))
        return clean.isEmpty ? nil : clean
    }
}

/// Reads and writes `saved.json` (App Group container). Atomic writes; a missing file is an empty library.
public struct SavedStore: Sendable {
    public let url: URL

    public init(directory: URL) { url = directory.appendingPathComponent("saved.json") }

    public func load() -> SavedLibrary {
        guard let data = try? Data(contentsOf: url) else { return SavedLibrary() }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode(SavedLibrary.self, from: data)) ?? SavedLibrary()
    }

    public func save(_ library: SavedLibrary) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        try encoder.encode(library).write(to: url, options: .atomic)
    }
}
