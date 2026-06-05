import SwiftUI
import AppKit

/// The reading surface. Optional minimap panel on the left pushes the reader
/// pane right. All input flows through one key handler (vim-style).
struct ReaderView: View {
    @EnvironmentObject var model: ReaderModel
    @EnvironmentObject var theme: ThemeManager
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 0) {
            if model.showMinimap && model.hasDocument {
                MinimapPanel()
                    .layoutPriority(1)   // keep full width; the reader pane flexes instead
                Divider()
            }
            readerPane
        }
        .frame(minWidth: 600, minHeight: 380)
        .background(WindowAccessor { $0.setFrameAutosaveName("FinFlowReaderWindow") })
        .focusable()
        .focusEffectDisabled()
        .focused($focused)
        .onAppear { focused = true }
        // Subscribe to .repeat too so holding a key keeps moving. Swallow
        // non-command keys (return .handled) so macOS doesn't beep on keys we
        // don't act on; let ⌘-shortcuts fall through to the menu.
        .onKeyPress(phases: [.down, .repeat]) { press in
            if press.modifiers.contains(.command) { return .ignored }
            _ = model.handleKey(
                characters: keyString(press),
                isReturn: press.key == .return,
                isEscape: press.key == .escape,
                isBackspace: press.key == .delete
            )
            return .handled
        }
    }

    private var readerPane: some View {
        ZStack {
            theme.background

            VStack(spacing: 24) {
                Spacer()
                if model.hasDocument {
                    ORPWordView(split: model.currentSplit)
                } else {
                    VStack(spacing: 10) {
                        Image(systemName: "book.pages")
                            .font(.system(size: 44))
                            .foregroundStyle(theme.word.opacity(0.35))
                        Text("Open a file from the menu bar to begin")
                            .font(.title3)
                            .foregroundStyle(theme.word.opacity(0.5))
                    }
                }
                Spacer()
                footer
            }
            .padding(.horizontal, 24)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var footer: some View {
        VStack(spacing: 8) {
            if model.commandMode {
                Text(":\(model.commandBuffer)")
                    .font(.system(size: 15, design: .monospaced))
                    .foregroundStyle(theme.accent)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 12)
            } else if model.hasDocument {
                HStack {
                    Text(model.statusLine)
                    if let n = model.pendingCount {
                        Text("⟨\(n)⟩").foregroundStyle(theme.accent)
                    }
                }
                .font(.system(size: 14, design: .monospaced))
                .foregroundStyle(theme.word.opacity(0.75))
            }
            Text("space play · h/l word · j/k sentence · [/] para · {/} chapter · gg/G ends · </> speed · m map · : cmd · q close")
                .font(.system(size: 11))
                .foregroundStyle(theme.word.opacity(0.3))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .padding(.bottom, 18)
    }

    /// Normalize a KeyPress into the single character our handler expects
    /// (space included; control keys handled separately by the caller).
    private func keyString(_ press: KeyPress) -> String {
        if press.key == .space { return " " }
        return press.characters
    }
}

/// Bridges to the underlying `NSWindow` for free frame persistence.
struct WindowAccessor: NSViewRepresentable {
    let onResolve: (NSWindow) -> Void

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async { if let w = view.window { onResolve(w) } }
        return view
    }
    func updateNSView(_ nsView: NSView, context: Context) {}
}
