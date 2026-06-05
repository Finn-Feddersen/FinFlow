import Foundation

/// Shared text-structure helpers used by every extractor.
enum TextStructure {

    /// True if the token ends a sentence (terminal . ! or ? ignoring trailing
    /// quotes/brackets).
    static func endsSentence(_ word: String) -> Bool {
        let closers = Set(")]}\"'»”’")
        var chars = Array(word)
        while let last = chars.last, closers.contains(last) { chars.removeLast() }
        guard let last = chars.last else { return false }
        return ".!?".contains(last)
    }

    /// Sorted word indices where each sentence begins (always includes 0).
    static func sentenceStarts(_ words: [String]) -> [Int] {
        guard !words.isEmpty else { return [] }
        var starts = [0]
        for i in 0..<words.count where endsSentence(words[i]) {
            if i + 1 < words.count { starts.append(i + 1) }
        }
        return starts
    }
}

/// A chapter / outline entry: a labeled anchor into the word stream.
struct Chapter: Identifiable, Equatable {
    let id = UUID()
    var title: String
    var startIndex: Int   // index into Document.words where this chapter begins
    var depth: Int        // outline nesting level (0 = top)

    static func == (a: Chapter, b: Chapter) -> Bool {
        a.startIndex == b.startIndex && a.title == b.title && a.depth == b.depth
    }
}

/// The reading material with enough structure to navigate by chapter,
/// paragraph, and sentence, and to render the minimap.
///
/// `words` is the flat RSVP stream. The `*Starts` arrays are sorted, unique
/// word indices marking where each unit begins; they double as navigation
/// anchors and as tick positions for the minimap.
struct Document {
    var words: [String] = []
    var pageStarts: [Int] = []        // word index where each PDF page begins
    var paragraphStarts: [Int] = []   // word index where each paragraph begins
    var sentenceStarts: [Int] = []    // word index where each sentence begins
    var chapters: [Chapter] = []

    static let empty = Document()

    var isEmpty: Bool { words.isEmpty }
    var count: Int { words.count }

    /// Sorted anchors for chapter navigation; falls back to page starts when
    /// the PDF exposes no usable structure.
    var chapterAnchors: [Int] {
        chapters.isEmpty ? pageStarts : chapters.map(\.startIndex)
    }

    /// Index into `chapters` containing word `i`, or nil if unstructured.
    func chapterIndex(at i: Int) -> Int? {
        guard !chapters.isEmpty else { return nil }
        var result: Int? = nil
        for (k, c) in chapters.enumerated() {
            if c.startIndex <= i { result = k } else { break }
        }
        return result
    }

    /// The chapter containing word `i`, if any.
    func chapter(at i: Int) -> Chapter? {
        chapterIndex(at: i).map { chapters[$0] }
    }

    /// Word range [start, end) of the chapter containing word `i` — the slice
    /// the minimap renders. Without chapters, falls back to the current page.
    func chapterRange(at i: Int) -> Range<Int> {
        if let k = chapterIndex(at: i) {
            let start = chapters[k].startIndex
            let end = (k + 1 < chapters.count) ? chapters[k + 1].startIndex : count
            return start..<max(start, end)
        }
        // Page fallback.
        if let p = pageStarts.lastIndex(where: { $0 <= i }) {
            let start = pageStarts[p]
            let end = (p + 1 < pageStarts.count) ? pageStarts[p + 1] : count
            return start..<max(start, end)
        }
        return 0..<count
    }

    /// Word range of the heading at the top of the chapter containing `i`,
    /// used to tint heading text in the minimap. Heuristic: from the chapter
    /// start to the next paragraph break, capped to a short line.
    func headingRange(at i: Int) -> Range<Int> {
        guard let c = chapter(at: i) else { return i..<i }
        let start = c.startIndex
        let nextPara = paragraphStarts.first(where: { $0 > start }) ?? count
        let end = min(nextPara, start + 12, count)
        return start..<max(start, end)
    }
}
