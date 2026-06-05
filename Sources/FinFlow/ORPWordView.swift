import SwiftUI

/// Renders one word as three spans with the red pivot letter pinned to the
/// horizontal center of the available pane. The two side spans are equal
/// flexible halves, so the pivot glyph always lands at the same column (pane
/// center) for every word — the eye stays still while the words change.
struct ORPWordView: View {
    @EnvironmentObject var theme: ThemeManager
    let split: ORP.Split
    var fontSize: CGFloat = 64

    private var font: Font {
        .system(size: fontSize, weight: .bold, design: .monospaced)
    }

    var body: some View {
        HStack(spacing: 0) {
            Text(split.pre)
                .foregroundStyle(theme.word)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .trailing)

            Text(split.pivot)
                .foregroundStyle(theme.pivot)
                .lineLimit(1)
                .fixedSize()

            Text(split.post)
                .foregroundStyle(theme.word)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(font)
        .frame(maxWidth: .infinity)
        .overlay(alignment: .top) {
            // Faint tick directly above the centered pivot reinforces the anchor.
            Rectangle()
                .fill(theme.pivot.opacity(0.35))
                .frame(width: 1, height: fontSize * 0.28)
                .offset(y: -fontSize * 0.55)
        }
    }
}
