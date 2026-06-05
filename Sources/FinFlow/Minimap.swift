import SwiftUI

/// Left panel: a thin whole-document progress bar with chapter ticks, beside a
/// windowed tiny-text view of the current chapter. Display-only — all
/// navigation happens through the keyboard. Colors come from the theme.
struct MinimapPanel: View {
    @EnvironmentObject var model: ReaderModel
    @EnvironmentObject var theme: ThemeManager

    static let width: CGFloat = 240

    var body: some View {
        HStack(spacing: 12) {
            GlobalProgressBar()
                .frame(width: 6)
            ChapterTextWindow()
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .padding(.vertical, 16)
        .padding(.horizontal, 12)
        .frame(width: Self.width)
        .frame(maxHeight: .infinity)
        .background(theme.panelBG)
        .clipped()   // keep tiny text from bleeding past the panel edge
    }
}

/// Vertical bar: top = document start, bottom = end. Ticks mark chapter (or
/// page) boundaries; the filled portion + dot show the reading position.
private struct GlobalProgressBar: View {
    @EnvironmentObject var model: ReaderModel
    @EnvironmentObject var theme: ThemeManager

    var body: some View {
        GeometryReader { geo in
            let h = geo.size.height
            let count = max(1, model.doc.count - 1)
            let y = CGFloat(model.progressFraction) * h

            ZStack(alignment: .top) {
                Capsule().fill(Color.white.opacity(0.06))
                Capsule().fill(theme.barFill)
                    .frame(height: max(2, y))
                    .frame(maxHeight: .infinity, alignment: .top)

                ForEach(Array(model.doc.chapterAnchors.enumerated()), id: \.offset) { _, anchor in
                    Rectangle()
                        .fill(theme.accent.opacity(0.5))
                        .frame(height: 1)
                        .offset(y: CGFloat(Double(anchor) / Double(count)) * h)
                }

                Circle()
                    .fill(theme.accent)
                    .frame(width: 7, height: 7)
                    .offset(x: -0.5, y: min(max(0, y - 3.5), h - 7))
            }
            .frame(width: 6)
        }
    }
}

/// Tiny real text of the current chapter, windowed around the current word and
/// vertically centered so the highlighted current word sits near the middle of
/// the panel. Heading words are tinted; recomputing the window keeps the
/// current word centered as you read (auto-follow).
private struct ChapterTextWindow: View {
    @EnvironmentObject var model: ReaderModel
    @EnvironmentObject var theme: ThemeManager

    private let windowRadius = 70   // words shown on each side of current

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let c = model.currentChapter {
                Text(c.title.trimmingCharacters(in: .whitespacesAndNewlines))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(theme.accent)
                    .lineLimit(3)
            }
            Spacer(minLength: 0)
            Text(windowText())
                .font(.system(size: 11, design: .serif))
                .lineSpacing(2)
                .frame(maxWidth: .infinity, alignment: .leading)
            Spacer(minLength: 0)
        }
        .frame(maxHeight: .infinity)
    }

    private func windowText() -> AttributedString {
        let doc = model.doc
        guard !doc.isEmpty else { return AttributedString("") }

        let range = doc.chapterRange(at: model.index)
        let lo = max(range.lowerBound, model.index - windowRadius)
        let hi = min(range.upperBound, model.index + windowRadius)
        let heading = doc.headingRange(at: model.index)

        var out = AttributedString("")
        for i in lo..<hi {
            var piece = AttributedString(doc.words[i] + " ")
            if i == model.index {
                piece.foregroundColor = theme.word
                piece.backgroundColor = theme.currentBG
            } else if heading.contains(i) {
                piece.foregroundColor = theme.accent
            } else {
                piece.foregroundColor = theme.body
            }
            out += piece
        }
        return out
    }
}
