import Foundation
import PDFKit

/// Extracts a structured `Document` from a PDF: the flat word stream plus
/// page / paragraph / sentence anchors and the chapter outline.
enum PDFExtractor {

    static func extract(from url: URL) -> Document {
        guard let pdf = PDFDocument(url: url) else { return .empty }

        var words: [String] = []
        var pageStarts: [Int] = []
        var paragraphStarts: [Int] = []
        var pageWordStart: [Int] = []   // pageWordStart[pageNumber] = first word index

        // --- Words, pages, paragraphs ---------------------------------------
        for p in 0..<pdf.pageCount {
            pageStarts.append(words.count)
            pageWordStart.append(words.count)
            guard let page = pdf.page(at: p), let raw = page.string else { continue }
            let cleaned = raw.replacingOccurrences(of: "\t", with: " ")

            // Group lines into paragraphs, breaking on blank lines. PDF text
            // doesn't carry true paragraph markup, so blank lines are our best
            // available signal.
            var para: [String] = []
            func flush() {
                guard !para.isEmpty else { return }
                paragraphStarts.append(words.count)
                words.append(contentsOf: para)
                para.removeAll(keepingCapacity: true)
            }
            for line in cleaned.split(separator: "\n", omittingEmptySubsequences: false) {
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                if trimmed.isEmpty {
                    flush()
                } else {
                    para.append(contentsOf: trimmed.split(whereSeparator: { $0 == " " }).map(String.init))
                }
            }
            flush()
        }

        // --- Sentences -------------------------------------------------------
        let sentenceStarts = TextStructure.sentenceStarts(words)

        // --- Chapters: PDF outline first, heuristic fallback ----------------
        var chapters: [Chapter] = []
        if let root = pdf.outlineRoot {
            collectOutline(root, depth: -1, pdf: pdf, pageWordStart: pageWordStart, into: &chapters)
        }
        if chapters.isEmpty {
            chapters = heuristicChapters(words: words, paragraphStarts: paragraphStarts)
        }
        chapters.sort { $0.startIndex < $1.startIndex }
        chapters = dedupeByStart(chapters)

        return Document(
            words: words,
            pageStarts: pageStarts,
            paragraphStarts: paragraphStarts.isEmpty && !words.isEmpty ? [0] : paragraphStarts,
            sentenceStarts: sentenceStarts,
            chapters: chapters
        )
    }

    // MARK: - Helpers

    private static func collectOutline(_ node: PDFOutline, depth: Int, pdf: PDFDocument,
                                       pageWordStart: [Int], into chapters: inout [Chapter]) {
        // The root node itself carries no label; only its descendants do.
        if depth >= 0, let label = node.label, !label.isEmpty,
           let page = node.destination?.page {
            let pageIndex = pdf.index(for: page)
            if pageIndex >= 0 && pageIndex < pageWordStart.count {
                chapters.append(Chapter(title: label, startIndex: pageWordStart[pageIndex], depth: depth))
            }
        }
        for i in 0..<node.numberOfChildren {
            if let child = node.child(at: i) {
                collectOutline(child, depth: depth + 1, pdf: pdf, pageWordStart: pageWordStart, into: &chapters)
            }
        }
    }

    /// Best-effort chapter detection when there's no PDF outline: short
    /// paragraphs that look like headings (Chapter/Part/Section N, numbered
    /// headings, or short ALL-CAPS lines).
    private static func heuristicChapters(words: [String], paragraphStarts: [Int]) -> [Chapter] {
        var result: [Chapter] = []
        for ps in paragraphStarts {
            let end = min(ps + 8, words.count)
            guard ps < end else { continue }
            let line = words[ps..<end].joined(separator: " ")
            if isHeadingLike(line) {
                result.append(Chapter(title: line, startIndex: ps, depth: 0))
            }
        }
        return result
    }

    private static func isHeadingLike(_ line: String) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return false }
        let lower = trimmed.lowercased()
        if lower.hasPrefix("chapter ") || lower.hasPrefix("part ") || lower.hasPrefix("section ") {
            return true
        }
        // Numbered heading: "1", "1.", "1.2", "1.2.3 Title"
        if let first = trimmed.split(separator: " ").first,
           first.allSatisfy({ $0.isNumber || $0 == "." }), first.contains(where: \.isNumber) {
            return true
        }
        // Short ALL-CAPS line.
        let wordCount = trimmed.split(separator: " ").count
        let letters = trimmed.filter(\.isLetter)
        if wordCount <= 6, !letters.isEmpty, letters.allSatisfy({ $0.isUppercase }) {
            return true
        }
        return false
    }

    private static func dedupeByStart(_ chapters: [Chapter]) -> [Chapter] {
        var seen = Set<Int>()
        var out: [Chapter] = []
        for c in chapters where !seen.contains(c.startIndex) {
            seen.insert(c.startIndex)
            out.append(c)
        }
        return out
    }
}
