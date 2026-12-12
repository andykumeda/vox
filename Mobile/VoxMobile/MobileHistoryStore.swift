import Combine
import Foundation
import VoxCore

@MainActor
final class MobileHistoryStore: ObservableObject {
    @Published private(set) var entries: [DictationEntry] = []
    @Published private(set) var errorMessage: String?
    private let file: MobileHistoryFile?

    init(fileURL: URL? = try? MobileAppGroup.historyURL()) {
        file = fileURL.map { MobileHistoryFile(fileURL: $0) }
        reload()
    }

    func reload() {
        do {
            guard let file else { throw MobileAppGroupError.containerUnavailable }
            entries = try file.load()
            errorMessage = nil
        } catch {
            errorMessage = "History unavailable. Unlock your device and try again."
        }
    }

    func record(text: String, rawText: String, durationSec: Double) {
        let entry = DictationEntry(
            mode: "prose",
            durationSec: durationSec,
            wordCount: text.split(whereSeparator: \.isWhitespace).count,
            text: text,
            rawText: rawText
        )
        update { $0.append(entry) }
    }

    func delete(at offsets: IndexSet) {
        let ids = Set(offsets.filter { entries.indices.contains($0) }.map { entries[$0].id })
        guard !ids.isEmpty else { return }
        update { current in current.removeAll { ids.contains($0.id) } }
    }

    private func update(_ change: (inout [DictationEntry]) -> Void) {
        do {
            guard let file else { throw MobileAppGroupError.containerUnavailable }
            entries = try file.update(change)
            errorMessage = nil
        } catch {
            errorMessage = "History change not saved. Existing history was preserved."
        }
    }
}
