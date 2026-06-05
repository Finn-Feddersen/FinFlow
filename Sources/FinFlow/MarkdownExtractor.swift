import Foundation

/// Builds a structured `Document` from Markdown (or plain text). ATX headings
/// (`#`…`######`) become chapters; blank lines and list/quote items break
/// paragraphs; inline formatting is stripped to leave clean reading text.
enum MarkdownExtractor {

    static func extract(from url: URL) -> Document {
        guard let text = try? String(contentsOf: url, encoding: .utf8) else {
            // Fall back to a lenient encoding for non-UTF8 files.
            guard let data = try? Data(contentsOf: url),
                  let s = String(data: data, encoding: .isoLatin1) else { return .empty }
            return build(from: s)
        }
        return build(from: text)
    }

    static func build(from text: String) -> Document {
        var words: [String] = []
        var paragraphStarts: [Int] = []
        var chapters: [Chapter] = []

        var para: [String] = []
        func flush() {
            guard !para.isEmpty else { return }
            paragraphStarts.append(words.count)
            words.append(contentsOf: para)
            para.removeAll(keepingCapacity: true)
        }
        func addParagraph(_ s: String) {
            let tokens = s.split(whereSeparator: { $0 == " " }).map(String.init)
            guard !tokens.isEmpty else { return }
            flush()                       // each block is its own paragraph
            para = tokens
            flush()
        }

        var inFence = false
        let lines = text.replacingOccurrences(of: "\t", with: "    ")
            .components(separatedBy: .newlines)

        for rawLine in lines {
            let line = rawLine

            // Fenced code blocks: keep contents as plain reading text.
            if line.trimmingCharacters(in: .whitespaces).hasPrefix("```") {
                inFence.toggle()
                flush()
                continue
            }
            if inFence {
                let code = line.trimmingCharacters(in: .whitespaces)
                if code.isEmpty { flush() } else { addParagraph(code) }
                continue
            }

            let trimmed = line.trimmingCharacters(in: .whitespaces)

            if trimmed.isEmpty { flush(); continue }

            // ATX heading -> chapter.
            if let (level, title) = parseHeading(trimmed) {
                flush()
                let clean = stripInline(title)
                let start = words.count
                paragraphStarts.append(start)
                words.append(contentsOf: clean.split(whereSeparator: { $0 == " " }).map(String.init))
                if !clean.isEmpty {
                    chapters.append(Chapter(title: clean, startIndex: start, depth: level - 1))
                }
                flush()
                continue
            }

            // Horizontal rule -> paragraph break.
            if trimmed == "---" || trimmed == "***" || trimmed == "___" { flush(); continue }

            // List item / blockquote -> strip marker, treat as its own block.
            let body = stripLineMarker(trimmed)
            addParagraph(stripInline(body))
        }
        flush()

        return Document(
            words: words,
            pageStarts: words.isEmpty ? [] : [0],
            paragraphStarts: paragraphStarts.isEmpty && !words.isEmpty ? [0] : paragraphStarts,
            sentenceStarts: TextStructure.sentenceStarts(words),
            chapters: chapters
        )
    }

    // MARK: - Line parsing

    /// Returns (level, title) for an ATX heading like `## Title`.
    private static func parseHeading(_ line: String) -> (Int, String)? {
        guard line.hasPrefix("#") else { return nil }
        var level = 0
        var rest = Substring(line)
        while rest.first == "#" { level += 1; rest = rest.dropFirst() }
        guard level >= 1, level <= 6, rest.first == " " || rest.isEmpty else { return nil }
        return (level, rest.trimmingCharacters(in: .whitespaces))
    }

    /// Strips a leading list bullet (`- `, `* `, `+ `, `1. `) or blockquote (`> `).
    private static func stripLineMarker(_ s: String) -> String {
        var t = Substring(s)
        while t.first == ">" { t = t.dropFirst(); if t.first == " " { t = t.dropFirst() } }
        if let f = t.first, "-*+".contains(f), t.dropFirst().first == " " {
            return String(t.dropFirst(2))
        }
        // Ordered list: digits then ". "
        let digits = t.prefix(while: \.isNumber)
        if !digits.isEmpty {
            let after = t.dropFirst(digits.count)
            if after.first == ".", after.dropFirst().first == " " {
                return String(after.dropFirst(2))
            }
        }
        return String(t)
    }

    /// Removes inline Markdown formatting, leaving readable text.
    private static func stripInline(_ s: String) -> String {
        var out = s
        // Images ![alt](url) -> alt ; links [text](url) -> text
        out = replace(out, pattern: #"!\[([^\]]*)\]\([^)]*\)"#, with: "$1")
        out = replace(out, pattern: #"\[([^\]]+)\]\([^)]*\)"#, with: "$1")
        // Emphasis / code / strikethrough markers.
        for token in ["**", "__", "~~", "*", "_", "`"] {
            out = out.replacingOccurrences(of: token, with: "")
        }
        // Stray heading/pipe characters.
        out = out.replacingOccurrences(of: "|", with: " ")
        return out.trimmingCharacters(in: .whitespaces)
    }

    private static func replace(_ s: String, pattern: String, with template: String) -> String {
        guard let re = try? NSRegularExpression(pattern: pattern) else { return s }
        let range = NSRange(s.startIndex..., in: s)
        return re.stringByReplacingMatches(in: s, range: range, withTemplate: template)
    }
}
