import XCTest
@testable import vox

final class RecordingArchiveTests: XCTestCase {
    func testLaunchCleanupOnlyRemovesTemporaryWAVFiles() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let folder = root.appendingPathComponent("folder.wav")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        for name in ["dictation.wav", "other.WAV", "notes.txt", "folder.wav/file.wav"] {
            try Data([0]).write(to: root.appendingPathComponent(name))
        }

        XCTAssertEqual(RecordingArchive.removeLeftoverRecordings(in: root), 2)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: root.path).sorted(), ["folder.wav", "notes.txt"])
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.path), ["file.wav"])
        XCTAssertEqual(RecordingArchive.removeLeftoverRecordings(in: root), 0)
    }
}
