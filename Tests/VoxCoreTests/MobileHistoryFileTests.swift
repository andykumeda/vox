import Foundation
import XCTest
@testable import VoxCore

final class MobileHistoryFileTests: XCTestCase {
    private let key = Data(repeating: 0x42, count: 32)
    private let first = DictationEntry(mode: "prose", durationSec: 1, wordCount: 1, text: "First")

    func testUnreadableHistoryBlocksChangesUntilKeyRecovers() throws {
        struct Locked: Error {}
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        var locked = false
        let file = MobileHistoryFile(fileURL: url) {
            if locked { throw Locked() }
            return self.key
        }
        XCTAssertTrue(try file.load().isEmpty)
        _ = try file.update { $0.append(first) }
        let original = try Data(contentsOf: url)
        XCTAssertTrue(TranscriptCipher.isEncryptedEnvelope(original))
        locked = true
        XCTAssertThrowsError(try file.load())
        XCTAssertThrowsError(try file.update { $0.removeAll() })
        XCTAssertThrowsError(try file.update { $0.append(first) })
        XCTAssertEqual(try Data(contentsOf: url), original)
        locked = false
        let second = DictationEntry(mode: "prose", durationSec: 1, wordCount: 1, text: "Second")
        _ = try file.update { $0.append(second) }
        XCTAssertEqual(try file.load().map(\.id), [first.id, second.id])
    }

    func testCorruptFileIsPreservedAndValidLegacyHistoryMigrates() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        let file = MobileHistoryFile(fileURL: url) { self.key }
        let malformed = Data("unreadable".utf8)
        try malformed.write(to: url)
        XCTAssertThrowsError(try file.update { $0.append(first) })
        XCTAssertEqual(try Data(contentsOf: url), malformed)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        try encoder.encode([first]).write(to: url)
        XCTAssertEqual(try file.load().map(\.id), [first.id])
        XCTAssertTrue(TranscriptCipher.isEncryptedEnvelope(try Data(contentsOf: url)))
    }
}
