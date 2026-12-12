import Foundation

enum MeetingTranscriptFormat {
    case plain
    case timestamped
}

enum MeetingTranscriptFormatter {
    static func label(_ segment: TranscriptSegment) -> String {
        if segment.source == .local { return "Microphone" }
        if let id = segment.speakerID { return "Speaker \(id)" }
        return "Other"
    }

    static func render(_ session: TranscriptSession, format: MeetingTranscriptFormat) -> String {
        switch format {
        case .plain:
            var output = ""
            var currentLabel: String?
            for segment in session.segments {
                let segmentLabel = label(segment)
                if segmentLabel != currentLabel {
                    if !output.isEmpty { output += "\n\n" }
                    output += "\(segmentLabel): \(segment.text)"
                    currentLabel = segmentLabel
                } else {
                    output += " " + segment.text
                }
            }
            return output
        case .timestamped:
            return session.segments.map { segment in
                "[\(formatTime(segment.startTime))] \(label(segment)): \(segment.text)"
            }.joined(separator: "\n")
        }
    }

    static func formatTime(_ time: Double) -> String {
        let total = Int(time)
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let seconds = total % 60
        if hours > 0 { return String(format: "%d:%02d:%02d", hours, minutes, seconds) }
        return String(format: "%02d:%02d", minutes, seconds)
    }
}

extension TranscriptSession {
    var transcriptionProgress: String {
        chunksTotal > 0 ? "Transcribing \(chunksCompleted)/\(chunksTotal)" : "Transcribing…"
    }

    func elapsed(at now: Date) -> String {
        guard let end = endedAt ?? (status == .recording ? now : nil) else { return "--:--" }
        return MeetingTranscriptFormatter.formatTime(max(0, end.timeIntervalSince(startedAt)))
    }
}
