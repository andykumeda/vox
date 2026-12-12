import AppKit
import Combine
import SwiftUI

@MainActor
public final class MeetingTranscriptsWindow {
    public static let shared = MeetingTranscriptsWindow()

    private var window: NSWindow?
    private lazy var model = MeetingTranscriptsModel()

    func show(selecting id: UUID) {
        if let window {
            model.reload(selecting: id)
            bringToFront(window)
            return
        }
        if model.sessions.contains(where: { $0.id == id }) { model.selection = id }
        let view = MeetingTranscriptsView(model: model)
        let hosting = NSHostingController(rootView: view)
        let win = NSWindow(contentViewController: hosting)
        win.title = "Meeting Transcripts"
        win.setContentSize(NSSize(width: 720, height: 480))
        win.styleMask = [.titled, .closable, .resizable, .miniaturizable]
        // Follow the user across Spaces / full-screen apps so the transcript
        // browser stays reachable like the floating meeting HUD.
        win.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        win.center()
        win.isReleasedWhenClosed = false
        self.window = win
        bringToFront(win)
    }

    private func bringToFront(_ window: NSWindow) {
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }
}

@MainActor
final class MeetingTranscriptsModel: ObservableObject {
    @Published var sessions: [TranscriptSession] = []
    @Published var selection: UUID?
    private let store: MeetingTranscriptStore
    private var observer: NSObjectProtocol?

    init(store: MeetingTranscriptStore = MeetingTranscriptStore()) {
        self.store = store
        reload()
        observer = NotificationCenter.default.addObserver(
            forName: .meetingTranscriptStoreDidChange, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.reload() }
        }
    }

    deinit {
        if let o = observer { NotificationCenter.default.removeObserver(o) }
    }

    func reload(selecting id: UUID? = nil) {
        sessions = store.list()
        if let id, sessions.contains(where: { $0.id == id }) {
            selection = id
        } else if selected() == nil {
            selection = sessions.first?.id
        }
    }

    func selected() -> TranscriptSession? {
        guard let id = selection else { return nil }
        return sessions.first { $0.id == id }
    }

    func delete(_ id: UUID) {
        let alert = NSAlert()
        alert.messageText = "Delete this transcript?"
        alert.informativeText = "This permanently removes the saved transcript, summary and any retained recordings."
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Cancel").keyEquivalent = "\r"
        alert.addButton(withTitle: "Delete").hasDestructiveAction = true
        guard alert.runModal() == .alertSecondButtonReturn else { return }
        do {
            try store.delete(id: id)
            reload()
        } catch {
            showError("Couldn’t delete the meeting", error.localizedDescription)
        }
    }

    private func showError(_ title: String, _ message: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.alertStyle = .warning
        alert.runModal()
    }

    func cancelActive(_ id: UUID) {
        if MeetingTranscriptionSession.shared.activeSessionID == id {
            MeetingTranscriptionSession.shared.cancel()
        }
    }

    func export(_ session: TranscriptSession, format: MeetingTranscriptFormat) {
        guard session.hasTranscriptText else { return }
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "\(session.title).txt"
        panel.allowedContentTypes = [.plainText]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let body = MeetingTranscriptFormatter.render(session, format: format)
        do {
            try body.write(to: url, atomically: true, encoding: .utf8)
        } catch {
            showError("Couldn’t export the transcript", error.localizedDescription)
        }
    }

    func copy(_ session: TranscriptSession, to pasteboard: NSPasteboard = .general) {
        guard session.hasTranscriptText else { return }
        let body = MeetingTranscriptFormatter.render(session, format: .plain)
        pasteboard.clearContents()
        if !pasteboard.setString(body, forType: .string) {
            showError("Couldn’t copy the transcript", "Try again or use Export to save a text file.")
        }
    }
}

@MainActor
struct MeetingTranscriptsView: View {
    @StateObject private var model: MeetingTranscriptsModel

    init(model: MeetingTranscriptsModel? = nil) {
        _model = StateObject(wrappedValue: model ?? MeetingTranscriptsModel())
    }

    var body: some View {
        HSplitView {
            sidebar.frame(minWidth: 200, idealWidth: 220, maxWidth: 280)
            detail.frame(minWidth: 420)
        }
        .frame(minWidth: 600, minHeight: 360)
    }

    private var sidebar: some View {
        List(selection: $model.selection) {
            ForEach(model.sessions, id: \.id) { session in
                SidebarRow(session: session, onCancel: { model.cancelActive(session.id) })
                    .tag(session.id)
            }
        }
    }

    @ViewBuilder
    private var detail: some View {
        if let s = model.selected() {
            VStack(alignment: .leading, spacing: 0) {
                ViewThatFits(in: .horizontal) {
                    HStack {
                        Text(s.title).font(.headline).fixedSize()
                        Spacer()
                        actions(for: s)
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Text(s.title).font(.headline).lineLimit(2).help(s.title)
                        actions(for: s)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }.padding()
                Divider()
                if s.backgroundMicrophoneDetected {
                    Text("No speech was detected in part of the microphone recording. Audio is retained for review.").font(.callout).padding()
                }
                if !s.captureWarnings.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Label("Partial recording", systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                        Text(s.captureWarnings.joined(separator: "\n"))
                            .textSelection(.enabled)
                    }.font(.callout).padding()
                    Divider()
                }
                if s.status == .failed, let reason = s.failureReason {
                    HStack(alignment: .top) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.red)
                        Text(reason)
                            .textSelection(.enabled)
                            .font(.callout)
                    }.padding()
                    Divider()
                }
                if let summary = s.summary, !summary.isEmpty {
                    DisclosureGroup {
                        // Cap the summary's vertical footprint so the transcript
                        // below stays readable on long summaries. Scrolls
                        // internally when the markdown overflows the cap.
                        ScrollView(.vertical, showsIndicators: true) {
                            Text(summary)
                                .textSelection(.enabled)
                                .font(.callout)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.top, 4)
                                .padding(.trailing, 8)
                        }
                        .frame(maxHeight: 180)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "sparkles")
                            Text("Summary").font(.subheadline).bold()
                        }
                    }
                    .padding(.horizontal)
                    .padding(.vertical, 8)
                    Divider()
                }
                if !s.rawSegments.isEmpty, s.rawSegments != s.segments {
                    DisclosureGroup("Raw provider transcript comparison") {
                        ScrollView(.vertical, showsIndicators: true) {
                            Text(meetingComparison(s))
                                .font(.system(.caption, design: .monospaced))
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.top, 4)
                        }
                        .frame(maxHeight: 180)
                    }
                    .padding(.horizontal)
                    .padding(.vertical, 8)
                    Divider()
                }
                ScrollView(.vertical, showsIndicators: true) {
                    LazyVStack(alignment: .leading, spacing: 6) {
                        ForEach(Array(s.segments.enumerated()), id: \.offset) { _, seg in
                            HStack(alignment: .top) {
                                Text(MeetingTranscriptFormatter.formatTime(seg.startTime))
                                    .font(.system(.caption, design: .monospaced))
                                    .foregroundStyle(.secondary)
                                    .frame(width: 60, alignment: .leading)
                                HStack(spacing: 5) {
                                    Circle().fill(speakerColor(seg)).frame(width: 7, height: 7)
                                    Text(MeetingTranscriptFormatter.label(seg)).font(.caption.bold())
                                }
                                .frame(width: 86, alignment: .leading)
                                Text(seg.text).textSelection(.enabled)
                            }.padding(.horizontal)
                        }
                    }.padding(.vertical, 6)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .scrollIndicators(.visible)
            }
        } else if model.sessions.isEmpty {
            VStack(spacing: 8) {
                Text("No meeting transcripts yet.")
                    .foregroundStyle(.secondary)
                Text("Open Meeting from the menu bar, then click Record in the floating panel.")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            VStack(spacing: 8) {
                Text("Select a meeting from the list.")
                    .foregroundStyle(.secondary)
                Text("\(model.sessions.count) saved.")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func actions(for session: TranscriptSession) -> some View {
        let hasText = session.hasTranscriptText
        return HStack {
            Button { model.copy(session) } label: {
                Label("Copy Transcript", systemImage: "doc.on.doc")
            }
            .disabled(!hasText)
            .help(hasText ? "Copy the plain-text transcript" : "No transcript text to copy yet")
            Menu("Export…") {
                Button("Plain Text") { model.export(session, format: .plain) }
                Button("Timestamped Text") { model.export(session, format: .timestamped) }
            }
            .disabled(!hasText)
            Button("Delete…") { model.delete(session.id) }
                .disabled(session.status.isActive)
        }
        .fixedSize()
    }

    private func meetingComparison(_ session: TranscriptSession) -> String {
        let raw = session.rawSegments.map(\.text).joined(separator: " ")
        let final = session.segments.map(\.text).joined(separator: " ")
        return TranscriptComparison.diff(raw: raw, final: final)
    }

    private func speakerColor(_ seg: TranscriptSegment) -> Color {
        if seg.source == .local { return .green }
        if let id = seg.speakerID {
            let palette: [Color] = [.blue, .purple, .orange, .pink, .teal, .indigo, .brown, .red]
            return palette[(id % palette.count + palette.count) % palette.count]
        }
        return .purple
    }
}

private struct SidebarRow: View {
    let session: TranscriptSession
    let onCancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(session.title).font(.body)
            HStack(spacing: 6) {
                if let end = session.endedAt {
                    Text(session.elapsed(at: end)).foregroundStyle(.secondary).font(.caption)
                }
                statusBadge
                if !session.captureWarnings.isEmpty {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                        .help("Partial recording: \(session.captureWarnings.joined(separator: " "))")
                        .accessibilityLabel("Partial recording")
                }
                if session.status == .transcribing {
                    Button(action: onCancel) {
                        Image(systemName: "xmark.circle")
                    }.buttonStyle(.borderless)
                    .accessibilityLabel("Cancel transcription")
                    .help("Cancel transcription")
                }
            }
        }.padding(.vertical, 2)
    }

    @ViewBuilder
    private var statusBadge: some View {
        switch session.status {
        case .recording:
            Text("Recording").foregroundStyle(.red).font(.caption)
        case .chunking:
            Text("Chunking…").foregroundStyle(.orange).font(.caption)
        case .transcribing:
            Text(session.transcriptionProgress)
                .foregroundStyle(.orange).font(.caption)
        case .completed:
            Text("Done").foregroundStyle(.green).font(.caption)
        case .cancelled:
            Text("Cancelled").foregroundStyle(.secondary).font(.caption)
        case .failed:
            Text("Failed").foregroundStyle(.red).font(.caption)
        }
    }
}
