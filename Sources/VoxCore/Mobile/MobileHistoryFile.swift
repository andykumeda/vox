import Foundation

/// The mobile host is the only writer. Reload before every mutation so a
/// failed startup read can never be mistaken for an empty history.
public struct MobileHistoryFile {
    private let fileURL: URL
    private let keyProvider: () throws -> Data

    public init(
        fileURL: URL,
        keyProvider: @escaping () throws -> Data = { try TranscriptEncryptionKeyStore.shared.loadOrCreate() }
    ) {
        self.fileURL = fileURL
        self.keyProvider = keyProvider
    }

    public func load() throws -> [DictationEntry] {
        try read(migrate: true)
    }

    public func update(_ change: (inout [DictationEntry]) -> Void) throws -> [DictationEntry] {
        var entries = try read(migrate: false)
        change(&entries)
        try write(entries)
        return entries
    }

    private func read(migrate: Bool) throws -> [DictationEntry] {
        let data: Data
        do {
            data = try Data(contentsOf: fileURL)
        } catch CocoaError.fileReadNoSuchFile {
            return []
        }
        let encrypted = TranscriptCipher.isEncryptedEnvelope(data)
        let plaintext = encrypted ? try TranscriptCipher(keyData: keyProvider()).open(data) : data
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let entries = try decoder.decode([DictationEntry].self, from: plaintext)
        if migrate && !encrypted { try write(entries) }
        return entries
    }

    private func write(_ entries: [DictationEntry]) throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let plaintext = try encoder.encode(entries)
        let cipher = try TranscriptCipher(keyData: keyProvider())
        let envelope = try cipher.seal(plaintext)
        try FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        try envelope.write(to: fileURL, options: .atomic)
    }
}
