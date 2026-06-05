import SwiftUI

/// Renders one word as three spans with the red pivot letter pinned to a fixed
/// horizontal anchor. The side columns are equal fixed widths, so the pivot
/// lands at the same pixel column for every word — the eye stays still while
/// the words change around it.
struct ORPWordView: View {
    let split: ORP.Split
    var fontSize: CGFloat = 64

    private var font: Font {
        .system(size: fontSize, weight: .bold, design: .monospaced)
    }

    // Monospace glyphs are ~0.6 × point size wide; reserve room for the ~13-char
    // prefix/suffix the ORP buckets can produce, plus a little slack.
    private var sideWidth: CGFloat { fontSize * 8 }
    private var pivotWidth: CGFloat { fontSize * 0.8 }

    var body: some View {
        HStack(spacing: 0) {
            Text(split.pre)
                .foregroundStyle(.white)
                .frame(width: sideWidth, alignment: .trailing)

            Text(split.pivot)
                .foregroundStyle(.red)
                .frame(width: pivotWidth, alignment: .center)

            Text(split.post)
                .foregroundStyle(.white)
                .frame(width: sideWidth, alignment: .leading)
        }
        .font(font)
        .lineLimit(1)
        .fixedSize()
        .overlay(alignment: .top) {
            // A faint tick above the pivot reinforces the anchor point.
            Rectangle()
                .fill(.red.opacity(0.35))
                .frame(width: 1, height: fontSize * 0.28)
                .offset(y: -fontSize * 0.55)
        }
    }
}
