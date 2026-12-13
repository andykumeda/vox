import Foundation
import XCTest
@testable import vox

final class WritingStyleTests: XCTestCase {
    private var tempDirectory: URL!
    private let suiteName = "vox-writing-style-tests-\(UUID().uuidString)"
    private var defaults: UserDefaults!

    override func setUpWithError() throws {
        tempDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("vox-writing-style-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tempDirectory, withIntermediateDirectories: true)
        defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: tempDirectory)
        defaults?.removePersistentDomain(forName: suiteName)
    }

    func testLinkedMarkdownIsReadFreshAndReplacesFallback() throws {
        let url = tempDirectory.appendingPathComponent("style.md")
        try "Use short sentences.".write(to: url, atomically: true, encoding: .utf8)
        let store = makeStore()
        try store.select(url)

        XCTAssertEqual(store.activeInstructions(fallback: "fallback"), "Use short sentences.")

        try "Keep my contractions.".write(to: url, atomically: true, encoding: .utf8)
        XCTAssertEqual(store.activeInstructions(fallback: "fallback"), "Keep my contractions.")
    }

    func testMissingLinkedFileFallsBackWithoutDiscardingBookmark() throws {
        let url = tempDirectory.appendingPathComponent("missing.md")
        let store = makeStore()
        try store.select(url)

        XCTAssertEqual(store.activeInstructions(fallback: "inline fallback"), "inline fallback")
        XCTAssertEqual(try store.linkedURL(), url)
    }

    func testOversizedStyleFileIsRejected() throws {
        let url = tempDirectory.appendingPathComponent("large.md")
        try Data(repeating: 0x41, count: WritingStyleSourceStore.maximumBytes + 1).write(to: url)
        let store = makeStore()
        try store.select(url)

        XCTAssertThrowsError(try store.loadExternal()) { error in
            XCTAssertEqual(error as? WritingStyleSourceError, .fileTooLarge)
        }
    }

    func testExportIsDeterministicAndContainsNoTranscriptBodies() {
        let entry = DictationEntry(
            timestamp: Date(timeIntervalSince1970: 100),
            mode: "prose",
            durationSec: 2,
            wordCount: 3,
            text: "I'm ready now.",
            rawText: "Um I'm ready now."
        )

        let first = WritingStyleExporter.markdown(dictations: [entry], meetings: [])
        let second = WritingStyleExporter.markdown(dictations: [entry], meetings: [])

        XCTAssertEqual(first, second)
        XCTAssertTrue(first.hasPrefix("---\nname: personal-writing-voice\n"))
        XCTAssertTrue(first.contains("## Choose the register before writing"))
        XCTAssertTrue(first.contains("## A practical composition prompt"))
        XCTAssertTrue(first.contains("## Final check"))
        XCTAssertTrue(first.contains("1 of 1 eligible dictations differed"))
        XCTAssertTrue(first.contains("500 prose dictations or 10,000–15,000 attributable words"))
        XCTAssertFalse(first.contains("I'm ready now."))
        XCTAssertFalse(first.contains("Um I'm ready now."))
    }

    func testExportInfersStyleFromRawDictationBeforeCleanup() {
        let entry = DictationEntry(
            timestamp: Date(timeIntervalSince1970: 100),
            mode: "prose",
            durationSec: 2,
            wordCount: 4,
            text: "The plan is clear.",
            rawText: "I think after the meeting we should probably wait until tomorrow because the current plan still depends on information that we do not have yet."
        )

        let result = WritingStyleExporter.markdown(dictations: [entry], meetings: [])

        XCTAssertTrue(result.contains("medium-to-long sentences that accumulate context and qualifications"))
        XCTAssertTrue(result.contains("raw prose dictation transcripts"))
        XCTAssertTrue(result.contains("Final dictation text is used only for raw-to-final cleanup comparisons"))
    }

    func testExportExcludesCommandsAndChatQuestions() {
        let entries = ["prose", "command", "chat"].map {
            DictationEntry(mode: $0, durationSec: 2, wordCount: 3, text: "Sample spoken text.", rawText: "Sample spoken text.")
        }

        let result = WritingStyleExporter.markdown(dictations: entries, meetings: [])

        XCTAssertTrue(result.contains("1 raw prose dictation transcripts"))
        XCTAssertTrue(result.contains("2 command-mode and AI chat dictations were excluded"))
    }

    func testExportUsesOnlyAttributableMeetingSpeech() {
        let session = TranscriptSession(
            id: UUID(),
            title: "Meeting",
            startedAt: Date(timeIntervalSince1970: 200),
            endedAt: Date(timeIntervalSince1970: 300),
            status: .completed,
            chunksTotal: 1,
            chunksCompleted: 1,
            segments: [
                TranscriptSegment(
                    startTime: 0, endTime: 1,
                    text: "LOCAL_PRIVATE_EXCERPT",
                    source: .local
                ),
                TranscriptSegment(
                    startTime: 1, endTime: 2,
                    text: "REMOTE_PRIVATE_EXCERPT",
                    source: .remote
                ),
            ],
            audioRetained: false
        )

        let result = WritingStyleExporter.markdown(dictations: [], meetings: [session])

        XCTAssertTrue(result.contains("1 explicitly local-speaker meeting segments"))
        XCTAssertTrue(result.contains("1 remote or unattributed meeting segments were excluded"))
        XCTAssertFalse(result.contains("LOCAL_PRIVATE_EXCERPT"))
        XCTAssertFalse(result.contains("REMOTE_PRIVATE_EXCERPT"))
    }

    func testEmptyExportIsStillAnImportableStarterSkill() {
        let result = WritingStyleExporter.markdown(dictations: [], meetings: [])

        XCTAssertTrue(result.hasPrefix("---\nname: personal-writing-voice\n"))
        XCTAssertTrue(result.contains("## Recommended sample size"))
        XCTAssertTrue(result.contains("## Safe starter instruction"))
    }

    func testTranscriptComparisonShowsRawAndFinal() {
        XCTAssertEqual(
            TranscriptComparison.diff(raw: "um hello", final: "Hello."),
            "− Raw: um hello\n+ Final: Hello."
        )
        XCTAssertEqual(TranscriptComparison.diff(raw: "same", final: "same"), "No changes.")
    }

    private func makeStore() -> WritingStyleSourceStore {
        WritingStyleSourceStore(
            defaults: defaults,
            bookmarkKey: "bookmark",
            makeBookmark: { Data($0.path.utf8) },
            resolveBookmark: { data in
                guard let path = String(data: data, encoding: .utf8) else {
                    throw CocoaError(.fileReadCorruptFile)
                }
                return (URL(fileURLWithPath: path), false)
            }
        )
    }
}
