import AppKit
import XCTest
@testable import vox
@testable import VoxCore

final class MeetingTranscriptFormatterTests: XCTestCase {
    func testPlainTextGroupsConsecutiveSegmentsBySpeaker() {
        let session = makeSession(segments: [
            TranscriptSegment(startTime: 0, endTime: 2, text: "First thought.", source: .local),
            TranscriptSegment(startTime: 2, endTime: 4, text: "More detail.", source: .local),
            TranscriptSegment(startTime: 4, endTime: 6, text: "Response.", source: .remote),
        ])

        XCTAssertEqual(
            MeetingTranscriptFormatter.render(session, format: .plain),
            "Microphone: First thought. More detail.\n\nOther: Response."
        )
    }

    func testTimestampedTextUsesDiarizedSpeakerLabelsAndHourFormat() {
        let session = makeSession(segments: [
            TranscriptSegment(
                startTime: 3_661, endTime: 3_663,
                text: "After an hour.", source: .remote, speakerID: 2
            ),
        ])

        XCTAssertEqual(
            MeetingTranscriptFormatter.render(session, format: .timestamped),
            "[1:01:01] Speaker 2: After an hour."
        )
    }

    func testTimerFreezesAfterStopAndHandlesMissingDuration() {
        var session = makeSession(segments: [])
        let now = session.startedAt.addingTimeInterval(3661)
        session.endedAt = nil
        session.status = .recording
        XCTAssertEqual(session.elapsed(at: now), "1:01:01")
        session.status = .transcribing
        session.chunksTotal = 0
        XCTAssertEqual(session.transcriptionProgress, "Transcribing…")
        XCTAssertEqual(session.elapsed(at: now), "--:--")
        session.endedAt = session.startedAt.addingTimeInterval(95)
        XCTAssertEqual(session.elapsed(at: now), "01:35")
    }

    @MainActor
    func testEmptyTranscriptLeavesClipboardAloneAndPartialTextCanBeCopied() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let model = MeetingTranscriptsModel(store: MeetingTranscriptStore(rootDirectory: root))
        let clipboard = NSPasteboard.withUniqueName()
        defer { clipboard.releaseGlobally() }
        clipboard.clearContents()
        XCTAssertTrue(clipboard.setString("Keep me", forType: .string))
        var session = makeSession(segments: [])
        model.copy(session, to: clipboard)
        session.segments = [TranscriptSegment(startTime: 0, endTime: 1, text: " \n ")]
        model.copy(session, to: clipboard)
        XCTAssertEqual(clipboard.string(forType: .string), "Keep me")
        session.status = .failed
        session.segments = [TranscriptSegment(startTime: 0, endTime: 1, text: "Partial")]
        model.copy(session, to: clipboard)
        XCTAssertEqual(clipboard.string(forType: .string), "Other: Partial")
    }

    @MainActor
    func testExplicitMeetingSelectionSurvivesReloadUntilDeleted() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = MeetingTranscriptStore(rootDirectory: root, keyProvider: { Data(repeating: 1, count: 32) })
        let earlier = makeSession(segments: [])
        let stopped = makeSession(segments: [])
        try store.save(earlier)
        let model = MeetingTranscriptsModel(store: store)
        XCTAssertEqual(model.selection, earlier.id)
        try store.save(stopped)
        model.reload(selecting: stopped.id)
        model.reload()
        XCTAssertEqual(model.selected()?.id, stopped.id)
        try store.delete(id: stopped.id)
        model.reload()
        XCTAssertEqual(model.selected()?.id, earlier.id)
    }

    private func makeSession(segments: [TranscriptSegment]) -> TranscriptSession {
        TranscriptSession(
            id: UUID(),
            title: "Test Meeting",
            startedAt: Date(timeIntervalSince1970: 0),
            endedAt: Date(timeIntervalSince1970: 60),
            status: .completed,
            chunksTotal: 1,
            chunksCompleted: 1,
            segments: segments,
            audioRetained: false
        )
    }
}
