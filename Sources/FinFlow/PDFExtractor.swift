import Foundation
import PDFKit

/// Extracts a flat word list from a PDF, replacing the prototype's `pypdf` path.
enum PDFExtractor {

    /// Returns every whitespace-separated token across all pages, in order.
    static func words(from url: URL) -> [String] {
        guard let doc = PDFDocument(url: url) else { return [] }

        var text = ""
        for i in 0..<doc.pageCount {
            if let page = doc.page(at: i), let s = page.string {
                text += s
                text += "\n"
            }
        }

        return text
            .replacingOccurrences(of: "\t", with: " ")
            .split(whereSeparator: { $0.isWhitespace })
            .map(String.init)
    }
}
