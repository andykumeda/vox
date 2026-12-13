import AppKit
import SwiftUI

struct HelpView: View {
    @State private var attributed: AttributedString?

    var body: some View {
        ScrollView {
            if let s = attributed {
                Text(s)
                    .padding(20)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
            } else {
                Text("Help unavailable.")
                    .foregroundStyle(.secondary)
                    .padding()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear { loadHelp() }
    }

    private func loadHelp() {
        guard let url = Bundle.main.url(forResource: "help", withExtension: "md"),
              let raw = try? String(contentsOf: url, encoding: .utf8) else { return }
        attributed = renderMarkdown(raw)
    }
}
