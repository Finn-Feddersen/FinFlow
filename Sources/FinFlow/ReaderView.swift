import SwiftUI
import AppKit

/// The reading surface: black canvas, centered ORP word, status + hint footer.
/// Captures keyboard controls (space / arrows / R / Q).
struct ReaderView: View {
    @EnvironmentObject var model: ReaderModel
    @FocusState private var focused: Bool

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 28) {
                Spacer()

                if model.hasDocument {
                    ORPWordView(split: model.currentSplit)
                } else {
                    VStack(spacing: 10) {
                        Image(systemName: "book.pages")
                            .font(.system(size: 44))
                            .foregroundStyle(.white.opacity(0.35))
                        Text("Open a PDF from the menu bar to begin")
                            .font(.title3)
                            .foregroundStyle(.white.opacity(0.5))
                    }
                }

                Spacer()

                VStack(spacing: 8) {
                    if model.hasDocument {
                        Text(model.statusLine)
                            .font(.system(size: 15, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.75))
                    }
                    Text("SPACE pause/resume    ←/→ ±25 wpm    R restart    Q quit")
                        .font(.system(size: 12))
                        .foregroundStyle(.white.opacity(0.3))
                }
                .padding(.bottom, 20)
            }
            .padding(.horizontal, 24)
        }
        .frame(minWidth: 720, minHeight: 400)
        .background(WindowAccessor { $0.setFrameAutosaveName("FinFlowReaderWindow") })
        .focusable()
        .focusEffectDisabled()
        .focused($focused)
        .onAppear { focused = true }
        .onKeyPress(.space) { model.toggle(); return .handled }
        .onKeyPress(.leftArrow) { model.adjustWPM(-25); return .handled }
        .onKeyPress(.rightArrow) { model.adjustWPM(25); return .handled }
        .onKeyPress(KeyEquivalent("r")) { model.restart(); return .handled }
        .onKeyPress(KeyEquivalent("q")) { NSApplication.shared.terminate(nil); return .handled }
    }
}

/// Bridges to the underlying `NSWindow` so we can opt into AppKit's free frame
/// persistence (size + position restored across launches).
struct WindowAccessor: NSViewRepresentable {
    let onResolve: (NSWindow) -> Void

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            if let window = view.window {
                onResolve(window)
            }
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {}
}
