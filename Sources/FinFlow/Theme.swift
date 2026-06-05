import SwiftUI
import AppKit

// MARK: - Hex <-> Color

extension Color {
    /// Parses `#RRGGBB` / `#RRGGBBAA` (the leading `#` is optional).
    init?(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("#") { s.removeFirst() }
        guard s.count == 6 || s.count == 8, let v = UInt64(s, radix: 16) else { return nil }
        let r, g, b, a: Double
        if s.count == 6 {
            r = Double((v & 0xFF0000) >> 16) / 255
            g = Double((v & 0x00FF00) >> 8) / 255
            b = Double(v & 0x0000FF) / 255
            a = 1
        } else {
            r = Double((v & 0xFF000000) >> 24) / 255
            g = Double((v & 0x00FF0000) >> 16) / 255
            b = Double((v & 0x0000FF00) >> 8) / 255
            a = Double(v & 0x000000FF) / 255
        }
        self = Color(.sRGB, red: r, green: g, blue: b, opacity: a)
    }

    func hexString() -> String {
        let ns = NSColor(self).usingColorSpace(.sRGB) ?? .black
        return String(format: "#%02X%02X%02X",
                      Int(round(ns.redComponent * 255)),
                      Int(round(ns.greenComponent * 255)),
                      Int(round(ns.blueComponent * 255)))
    }
}

// MARK: - Preset

struct ThemePreset {
    let name: String
    let background, word, pivot, accent, body, currentBG, barFill, panelBG: String

    static let all: [ThemePreset] = [classic, amber, nord, paper]

    static let classic = ThemePreset(
        name: "Classic Red", background: "#000000", word: "#FFFFFF", pivot: "#FF3B30",
        accent: "#DB6159", body: "#9E7777", currentBG: "#751F1F", barFill: "#802B2B", panelBG: "#170E0E")

    static let amber = ThemePreset(
        name: "Amber", background: "#000000", word: "#F5F5F0", pivot: "#FFB000",
        accent: "#FFB000", body: "#9A8C6A", currentBG: "#5A4500", barFill: "#7A5E00", panelBG: "#120F08")

    static let nord = ThemePreset(
        name: "Nord", background: "#2E3440", word: "#ECEFF4", pivot: "#BF616A",
        accent: "#88C0D0", body: "#8893A5", currentBG: "#434C5E", barFill: "#4C566A", panelBG: "#272C36")

    static let paper = ThemePreset(
        name: "Paper (light)", background: "#F5F0E6", word: "#1A1A1A", pivot: "#C0392B",
        accent: "#8B4A3B", body: "#6B5B4B", currentBG: "#E2D2B0", barFill: "#C9B89A", panelBG: "#EDE6D6")
}

// MARK: - Manager

/// Holds the editable color theme. Each color is stored as a hex string in
/// UserDefaults and exposed as a SwiftUI `Color`. `@Published` so all views
/// refresh live as hex values change.
@MainActor
final class ThemeManager: ObservableObject {
    static let shared = ThemeManager()

    @Published var backgroundHex: String { didSet { save(\.backgroundHex, "theme.background") } }
    @Published var wordHex: String       { didSet { save(\.wordHex, "theme.word") } }
    @Published var pivotHex: String      { didSet { save(\.pivotHex, "theme.pivot") } }
    @Published var accentHex: String     { didSet { save(\.accentHex, "theme.accent") } }
    @Published var bodyHex: String       { didSet { save(\.bodyHex, "theme.body") } }
    @Published var currentBGHex: String  { didSet { save(\.currentBGHex, "theme.currentBG") } }
    @Published var barFillHex: String    { didSet { save(\.barFillHex, "theme.barFill") } }
    @Published var panelBGHex: String    { didSet { save(\.panelBGHex, "theme.panelBG") } }

    private let defaults = UserDefaults.standard

    private init() {
        let d = UserDefaults.standard
        let p = ThemePreset.classic
        backgroundHex = d.string(forKey: "theme.background") ?? p.background
        wordHex       = d.string(forKey: "theme.word") ?? p.word
        pivotHex      = d.string(forKey: "theme.pivot") ?? p.pivot
        accentHex     = d.string(forKey: "theme.accent") ?? p.accent
        bodyHex       = d.string(forKey: "theme.body") ?? p.body
        currentBGHex  = d.string(forKey: "theme.currentBG") ?? p.currentBG
        barFillHex    = d.string(forKey: "theme.barFill") ?? p.barFill
        panelBGHex    = d.string(forKey: "theme.panelBG") ?? p.panelBG
    }

    private func save(_ key: KeyPath<ThemeManager, String>, _ defaultsKey: String) {
        defaults.set(self[keyPath: key], forKey: defaultsKey)
    }

    func apply(_ p: ThemePreset) {
        backgroundHex = p.background; wordHex = p.word; pivotHex = p.pivot
        accentHex = p.accent; bodyHex = p.body; currentBGHex = p.currentBG
        barFillHex = p.barFill; panelBGHex = p.panelBG
    }

    // Resolved colors (fall back to sensible defaults on invalid hex).
    var background: Color { Color(hex: backgroundHex) ?? .black }
    var word: Color       { Color(hex: wordHex) ?? .white }
    var pivot: Color      { Color(hex: pivotHex) ?? .red }
    var accent: Color     { Color(hex: accentHex) ?? .orange }
    var body: Color       { Color(hex: bodyHex) ?? .gray }
    var currentBG: Color  { Color(hex: currentBGHex) ?? .red.opacity(0.4) }
    var barFill: Color    { Color(hex: barFillHex) ?? .red }
    var panelBG: Color    { Color(hex: panelBGHex) ?? Color(white: 0.07) }
}
