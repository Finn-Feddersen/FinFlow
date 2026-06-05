import Foundation
import UniformTypeIdentifiers

/// Dispatches a file URL to the right extractor based on its type.
enum DocumentLoader {

    /// File extensions FinFlow can currently read.
    static let supportedExtensions: Set<String> = [
        "pdf", "md", "markdown", "mdown", "mkd", "txt", "text"
    ]

    /// UTTypes for the open panel.
    static var openPanelTypes: [UTType] {
        var types: [UTType] = [.pdf, .plainText, .text]
        if let md = UTType(filenameExtension: "md") { types.append(md) }
        if let markdown = UTType("net.daringfireball.markdown") { types.append(markdown) }
        return types
    }

    static func load(_ url: URL) -> Document {
        switch url.pathExtension.lowercased() {
        case "pdf":
            return PDFExtractor.extract(from: url)
        default:
            // Markdown / plain text (and a sensible fallback for anything else).
            return MarkdownExtractor.extract(from: url)
        }
    }
}
