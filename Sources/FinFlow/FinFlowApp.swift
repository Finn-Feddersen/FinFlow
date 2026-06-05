import SwiftUI
import AppKit
import UniformTypeIdentifiers

@main
struct FinFlowApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var model = ReaderModel.shared
    @StateObject private var theme = ThemeManager.shared

    var body: some Scene {
        Window("FinFlow Reader", id: Self.readerWindowID) {
            ReaderView()
                .environmentObject(model)
                .environmentObject(theme)
        }
        .defaultSize(width: 1120, height: 640)
        .windowResizability(.contentMinSize)

        Settings {
            ThemeSettingsView()
                .environmentObject(theme)
        }

        MenuBarExtra {
            MenuContent()
                .environmentObject(model)
        } label: {
            // The label view is always alive, so it's the right place to react
            // to external open requests (file opens / Finder Service).
            MenuBarLabel()
                .environmentObject(model)
        }
    }

    static let readerWindowID = "reader"
}

/// Menu-bar icon plus a hidden observer that opens/raises the reader window
/// when `showWindowToken` changes from outside the view hierarchy.
struct MenuBarLabel: View {
    @EnvironmentObject var model: ReaderModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Image(systemName: "book.pages")
            .onChange(of: model.showWindowToken) {
                openWindow(id: FinFlowApp.readerWindowID)
                NSApplication.shared.activate(ignoringOtherApps: true)
            }
    }
}

/// Contents of the menu-bar dropdown.
struct MenuContent: View {
    @EnvironmentObject var model: ReaderModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button("Open File…") { openFile() }
            .keyboardShortcut("o")

        Button("Show Reader") {
            openWindow(id: FinFlowApp.readerWindowID)
            NSApplication.shared.activate(ignoringOtherApps: true)
        }

        if model.hasDocument {
            Divider()
            Text("\(model.fileName) — \(model.index + 1)/\(model.doc.count)")
        }

        Divider()
        SettingsLink { Text("Theme Settings…") }
            .keyboardShortcut(",")

        Button("Quit FinFlow") { NSApplication.shared.terminate(nil) }
            .keyboardShortcut("q")
    }

    private func openFile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = DocumentLoader.openPanelTypes
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.prompt = "Read"

        NSApplication.shared.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url else { return }
        model.open(url: url)
    }
}

/// Menu-bar-resident behavior + entry points for opening files from outside the
/// app: "Open With" / drag-onto-icon (`application(_:open:)`) and the Finder
/// Service ("Read in FinFlow").
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        NSApp.servicesProvider = self
        NSUpdateDynamicServices()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    // Open With / drag onto app icon.
    func application(_ application: NSApplication, open urls: [URL]) {
        guard let url = urls.first else { return }
        Task { @MainActor in ReaderModel.shared.open(url: url) }
    }

    /// Finder Service handler. Declared in Info.plist (NSServices, NSMessage
    /// "readInFinFlow"); the user binds a shortcut in System Settings →
    /// Keyboard → Keyboard Shortcuts → Services.
    @objc func readInFinFlow(_ pboard: NSPasteboard, userData: String?,
                             error: AutoreleasingUnsafeMutablePointer<NSString>?) {
        let urls = pboard.readObjects(forClasses: [NSURL.self], options: nil) as? [URL] ?? []
        guard let url = urls.first(where: { DocumentLoader.supportedExtensions.contains($0.pathExtension.lowercased()) })
                ?? urls.first else { return }
        Task { @MainActor in ReaderModel.shared.open(url: url) }
    }

    /// Finder/anywhere Service for selected TEXT. Declared in Info.plist
    /// (NSMessage "readSelection"); works in any app, including web pages.
    @objc func readSelection(_ pboard: NSPasteboard, userData: String?,
                             error: AutoreleasingUnsafeMutablePointer<NSString>?) {
        guard let text = pboard.string(forType: .string),
              !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        Task { @MainActor in ReaderModel.shared.open(text: text) }
    }
}
