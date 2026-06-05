import SwiftUI
import AppKit
import UniformTypeIdentifiers

@main
struct FinFlowApp: App {
    @StateObject private var model = ReaderModel()

    var body: some Scene {
        Window("FinFlow Reader", id: Self.readerWindowID) {
            ReaderView()
                .environmentObject(model)
        }
        .defaultSize(width: 960, height: 540)
        .windowResizability(.contentMinSize)

        MenuBarExtra("FinFlow", systemImage: "book.pages") {
            MenuContent()
                .environmentObject(model)
        }
    }

    static let readerWindowID = "reader"
}

/// Contents of the menu-bar dropdown: open a PDF, reveal the reader, quit.
struct MenuContent: View {
    @EnvironmentObject var model: ReaderModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button("Open PDF…") { openPDF() }
            .keyboardShortcut("o")

        Button("Show Reader") {
            openWindow(id: FinFlowApp.readerWindowID)
            NSApplication.shared.activate(ignoringOtherApps: true)
        }

        if model.hasDocument {
            Divider()
            Text("\(model.fileName) — \(model.index + 1)/\(model.words.count)")
        }

        Divider()
        Button("Quit FinFlow") { NSApplication.shared.terminate(nil) }
            .keyboardShortcut("q")
    }

    private func openPDF() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.pdf]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.prompt = "Read"

        NSApplication.shared.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url else { return }

        model.load(url: url)
        openWindow(id: FinFlowApp.readerWindowID)
        NSApplication.shared.activate(ignoringOtherApps: true)
    }
}
