import SwiftUI

/// Settings pane (⌘,) for editing the color theme via hex values, with presets
/// and a live preview.
struct ThemeSettingsView: View {
    @EnvironmentObject var theme: ThemeManager

    var body: some View {
        Form {
            Section("Presets") {
                HStack {
                    ForEach(ThemePreset.all, id: \.name) { preset in
                        Button(preset.name) { theme.apply(preset) }
                    }
                }
            }

            Section("Colors") {
                colorRow("Background", $theme.backgroundHex)
                colorRow("Word text", $theme.wordHex)
                colorRow("ORP pivot letter", $theme.pivotHex)
                colorRow("Minimap accent / headings", $theme.accentHex)
                colorRow("Minimap body text", $theme.bodyHex)
                colorRow("Current-word highlight", $theme.currentBGHex)
                colorRow("Progress-bar fill", $theme.barFillHex)
                colorRow("Minimap background", $theme.panelBGHex)
            }

            Section("Preview") { preview }
        }
        .formStyle(.grouped)
        .frame(width: 460, height: 560)
    }

    private func colorRow(_ label: String, _ hex: Binding<String>) -> some View {
        HStack(spacing: 12) {
            Text(label).frame(width: 200, alignment: .leading)
            TextField("#RRGGBB", text: hex)
                .textFieldStyle(.roundedBorder)
                .font(.system(.body, design: .monospaced))
                .frame(width: 110)
            RoundedRectangle(cornerRadius: 5)
                .fill(Color(hex: hex.wrappedValue) ?? .clear)
                .frame(width: 34, height: 22)
                .overlay(RoundedRectangle(cornerRadius: 5).stroke(.secondary.opacity(0.4)))
        }
    }

    private var preview: some View {
        ZStack {
            theme.background
            HStack(spacing: 0) {
                Text("pre").foregroundStyle(theme.word)
                Text("s").foregroundStyle(theme.pivot)
                Text("entation").foregroundStyle(theme.word)
            }
            .font(.system(size: 34, weight: .bold, design: .monospaced))
        }
        .frame(height: 90)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}
