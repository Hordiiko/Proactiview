import Foundation

struct HistoryUnavailable: LocalizedError {
    var errorDescription: String? { L("history.error") }
}

actor ConversationStore {
    private let fileURL: URL
    private var readFailure: Error?
    private let decoder = JSONDecoder()
    private let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }()

    init(fileURL: URL? = nil) {
        if let fileURL {
            self.fileURL = fileURL
        } else {
            let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            self.fileURL = support
                .appendingPathComponent("Proactiview", isDirectory: true)
                .appendingPathComponent("conversations.json")
        }
    }

    func load() throws -> [Conversation] {
        do {
            let result = try decoder.decode([Conversation].self, from: Data(contentsOf: fileURL))
            readFailure = nil
            return result
        } catch CocoaError.fileReadNoSuchFile {
            // Po wcześniejszej odmowie zniknięcie pliku nie oznacza pierwszego uruchomienia.
            if let readFailure { throw readFailure }
            return []
        } catch {
            readFailure = error
            throw error
        }
    }

    func save(_ conversations: [Conversation], replacingHistory: Bool = false) throws {
        // Zwykła rozmowa nie może zastąpić historii, której nie udało się odczytać.
        if let readFailure, !replacingHistory || !(readFailure is DecodingError) { throw readFailure }
        let directory = fileURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try encoder.encode(conversations).write(to: fileURL, options: [.atomic, .completeFileProtection])
        readFailure = nil
    }

    func importArchive(_ data: Data) throws -> PortableArchive {
        let archive = try decoder.decode(PortableArchive.self, from: data)
        try archive.validate()
        return archive
    }
}
