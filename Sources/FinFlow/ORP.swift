import Foundation

/// Optimal Recognition Point math.
///
/// The ORP sits ~30–35% into a word, slightly left of center. It is purely
/// position-based — no linguistics. We compute it on the alphanumeric *core*
/// of a token so that leading/trailing punctuation (`"word,"`, `"(word)"`)
/// does not shift the pivot.
enum ORP {

    /// 0-based index of the ORP letter for a bare word (no surrounding punctuation).
    static func index(_ word: String) -> Int {
        let n = word.count
        switch n {
        case ...1:  return 0
        case ...5:  return 1
        case ...9:  return 2
        case ...13: return 3
        default:    return 4   // cap for very long words
        }
    }

    /// A token split into the three rendering spans: prefix, pivot letter, suffix.
    struct Split: Equatable {
        var pre: String
        var pivot: String
        var post: String
    }

    /// Split a token (which may carry punctuation) into ORP rendering spans.
    ///
    /// Punctuation is kept attached to the prefix/suffix but does not move the
    /// pivot — the index is computed against the alphanumeric core only.
    static func split(_ word: String) -> Split {
        let chars = Array(word)
        guard !chars.isEmpty else { return Split(pre: "", pivot: "", post: "") }

        // Locate the alphanumeric core boundaries.
        var start = 0
        while start < chars.count && !isCore(chars[start]) { start += 1 }
        var end = chars.count - 1
        while end > start && !isCore(chars[end]) { end -= 1 }

        // No alphanumeric characters at all (e.g. "—", "...") — pivot the first glyph.
        guard start <= end, isCore(chars[start]) else {
            return Split(pre: "",
                         pivot: String(chars[0]),
                         post: chars.count > 1 ? String(chars[1...]) : "")
        }

        let core = Array(chars[start...end])
        let i = index(String(core))            // always within core bounds
        let leading = String(chars[0..<start])
        let trailing = end + 1 < chars.count ? String(chars[(end + 1)...]) : ""

        let pre = leading + String(core[0..<i])
        let pivot = String(core[i])
        let post = String(core[(i + 1)...]) + trailing

        return Split(pre: pre, pivot: pivot, post: post)
    }

    private static func isCore(_ c: Character) -> Bool {
        c.isLetter || c.isNumber
    }
}
