import SwiftUI

/// Foundation's `AttributedString(markdown:)` only handles inline syntax.
/// Render headers / lists / fenced code blocks ourselves; run inline
/// markdown on each line so `**bold**` and `` `code` `` still resolve.
func renderMarkdown(
    _ raw: String,
    headingSizes: [CGFloat] = [22, 17, 14],
    codeColor: Color = .secondary
) -> AttributedString {
    var result = AttributedString()
    var inCode = false
    var codeBuf = ""

    func renderInline(_ s: String) -> AttributedString {
        (try? AttributedString(
            markdown: s,
            options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        )) ?? AttributedString(s)
    }

    func appendCode() {
        var code = AttributedString(codeBuf.trimmingCharacters(in: .newlines) + "\n\n")
        code.font = .system(.callout, design: .monospaced)
        code.foregroundColor = codeColor
        result.append(code)
        codeBuf = ""
    }

    for rawLine in raw.components(separatedBy: "\n") {
        if rawLine.trimmingCharacters(in: .whitespaces).hasPrefix("```") {
            if inCode { appendCode() }
            inCode.toggle()
            continue
        }
        if inCode {
            codeBuf += rawLine + "\n"
            continue
        }

        var line = rawLine
        var size: CGFloat?
        let level = line.prefix { $0 == "#" }.count
        let indent = line.prefix { $0 == " " }
        let item = line.dropFirst(indent.count)
        if level > 0, line.dropFirst(level).hasPrefix(" ") {
            line = String(line.dropFirst(level + 1))
            size = headingSizes[min(level, headingSizes.count) - 1]
        } else if item.hasPrefix("- ") || item.hasPrefix("* ") {
            line = indent + "  • " + item.dropFirst(2)
        }

        var attr = renderInline(line)
        if let size {
            attr.font = .system(size: size, weight: .semibold)
        }
        attr.append(AttributedString("\n"))
        result.append(attr)
    }
    // A reply that is still streaming, or was cut off, has an open code block.
    if inCode { appendCode() }
    return result
}
