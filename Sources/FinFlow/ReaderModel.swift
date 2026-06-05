import SwiftUI
import Foundation

/// Drives the RSVP reading loop and all navigation. Holds the structured
/// document, advances on a timer, and interprets a vim-style key stream
/// (motions, counts, and a `:` command line).
@MainActor
final class ReaderModel: ObservableObject {

    /// Shared instance so the app, menu, and AppDelegate (file opens, Service)
    /// all drive the same reader.
    static let shared = ReaderModel()

    @Published private(set) var doc: Document = .empty
    @Published private(set) var index: Int = 0
    @Published private(set) var isPaused: Bool = true
    @Published private(set) var finished: Bool = false
    @Published private(set) var fileName: String = ""
    @Published var wpm: Int = 300

    // Minimap + command-line UI state.
    @Published var showMinimap: Bool = true
    /// Bumped to ask the UI to open/raise the reader window (used by external
    /// file opens and the Finder Service, which run outside any view).
    @Published private(set) var showWindowToken: Int = 0
    @Published private(set) var commandMode: Bool = false
    @Published private(set) var commandBuffer: String = ""
    @Published private(set) var pendingCount: Int? = nil
    @Published private(set) var statusFlash: String = ""

    private var timer: Timer?
    private var currentURL: URL?
    private var pendingG = false
    private let defaults = UserDefaults.standard

    // MARK: - Derived state

    var hasDocument: Bool { !doc.isEmpty }
    var currentWord: String { index < doc.count ? doc.words[index] : "" }
    var currentSplit: ORP.Split { ORP.split(currentWord) }
    var currentChapter: Chapter? { doc.chapter(at: index) }

    var progressFraction: Double {
        guard doc.count > 1 else { return 0 }
        return Double(index) / Double(doc.count - 1)
    }

    var statusLine: String {
        guard hasDocument else { return "" }
        var parts = ["\(index + 1) / \(doc.count)"]
        if let c = currentChapter { parts.append(shorten(c.title)) }
        parts.append("\(Int(progressFraction * 100))%")
        parts.append("\(wpm) wpm")
        if finished { parts.append("DONE") }
        else if isPaused { parts.append("PAUSED") }
        return parts.joined(separator: "  •  ")
    }

    private func shorten(_ s: String, max: Int = 28) -> String {
        let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.count <= max ? t : String(t.prefix(max - 1)) + "…"
    }

    // MARK: - Loading

    /// Loads a file and asks the UI to show the reader window.
    func open(url: URL) {
        load(url: url)
        guard hasDocument else { return }
        showWindowToken &+= 1
    }

    /// Loads raw text (e.g. a selection from any app / webpage) and shows the
    /// reader. Parsed as Markdown/plain text; not persisted (no source file).
    func open(text: String, title: String = "Selection") {
        stopTimer()
        let extracted = MarkdownExtractor.build(from: text)
        guard !extracted.isEmpty else { return }
        doc = extracted
        currentURL = nil
        fileName = title
        finished = false
        isPaused = true
        index = 0
        showWindowToken &+= 1
    }

    func load(url: URL) {
        stopTimer()
        let extracted = DocumentLoader.load(url)
        guard !extracted.isEmpty else { return }

        doc = extracted
        currentURL = url
        fileName = url.lastPathComponent
        finished = false
        isPaused = true
        let saved = savedPosition(for: url)
        index = (saved > 0 && saved < doc.count) ? saved : 0
    }

    // MARK: - Playback

    func togglePlay() {
        guard hasDocument else { return }
        if finished { restart(); return }
        isPaused.toggle()
        if isPaused { stopTimer(); savePosition() } else { scheduleNext() }
    }

    func adjustWPM(_ delta: Int) {
        wpm = max(60, min(1000, wpm + delta))
        flash("\(wpm) wpm")
        if !isPaused { scheduleNext() }
    }

    func restart() {
        stopTimer()
        index = 0
        finished = false
        isPaused = true
        savePosition()
    }

    /// Closes the reader window and returns to the menu bar (the app keeps
    /// running thanks to the .accessory policy). Pauses and saves first.
    func closeWindow() {
        isPaused = true
        stopTimer()
        savePosition()
        NSApp.keyWindow?.close()
    }

    private func scheduleNext() {
        stopTimer()
        guard !isPaused, index < doc.count else { return }
        timer = Timer.scheduledTimer(withTimeInterval: delay(for: index), repeats: false) { [weak self] _ in
            Task { @MainActor in self?.advance() }
        }
    }

    private func advance() {
        guard !isPaused else { return }
        if index < doc.count - 1 {
            index += 1
            scheduleNext()
        } else {
            isPaused = true
            finished = true
            stopTimer()
            clearPosition()
        }
    }

    /// Display time for the word at `i`. Base cadence `60/wpm`, extended for
    /// long words and at sentence / paragraph boundaries (aids comprehension).
    private func delay(for i: Int) -> TimeInterval {
        let word = doc.words[i]
        let base = 60.0 / Double(wpm)
        var factor = 1.0

        let coreLength = word.reduce(into: 0) { if $1.isLetter || $1.isNumber { $0 += 1 } }
        if coreLength > 8 { factor += Double(coreLength - 8) / 4.0 * 0.5 }

        let next = i + 1
        if doc.paragraphStarts.contains(next) { factor += 1.2 }
        else if doc.sentenceStarts.contains(next) { factor += 0.8 }

        return base * factor
    }

    // MARK: - Navigation primitives

    private func move(to target: Int) {
        index = max(0, min(doc.count - 1, target))
        finished = false
        savePosition()
        if !isPaused { scheduleNext() }
    }

    private func consumeCount(default def: Int = 1) -> Int {
        let n = pendingCount ?? def
        pendingCount = nil
        return max(1, n)
    }

    /// Step `count` words.
    func stepWord(_ delta: Int) { move(to: index + delta) }

    /// Move to the `count`-th anchor relative to the current index.
    private func moveByAnchor(_ anchors: [Int], forward: Bool, count: Int) {
        guard !anchors.isEmpty else { return }
        if forward {
            var target = index, moved = 0
            for a in anchors where a > index {
                target = a; moved += 1
                if moved == count { break }
            }
            move(to: target)
        } else {
            let prior = anchors.filter { $0 < index }
            guard !prior.isEmpty else { move(to: anchors.first!); return }
            move(to: prior[max(0, prior.count - count)])
        }
    }

    func nextSentence(_ n: Int) { moveByAnchor(doc.sentenceStarts, forward: true, count: n) }
    func prevSentence(_ n: Int) { moveByAnchor(doc.sentenceStarts, forward: false, count: n) }
    func nextParagraph(_ n: Int) { moveByAnchor(doc.paragraphStarts, forward: true, count: n) }
    func prevParagraph(_ n: Int) { moveByAnchor(doc.paragraphStarts, forward: false, count: n) }
    func nextChapter(_ n: Int) {
        moveByAnchor(doc.chapterAnchors, forward: true, count: n)
        flashChapter()
    }
    func prevChapter(_ n: Int) {
        moveByAnchor(doc.chapterAnchors, forward: false, count: n)
        flashChapter()
    }

    func gotoStart() { move(to: 0) }
    func gotoEnd() { move(to: doc.count - 1) }
    func gotoWord(_ oneBased: Int) { move(to: oneBased - 1) }
    func gotoPercent(_ pct: Double) { move(to: Int((pct / 100.0) * Double(doc.count - 1))) }

    private func flashChapter() {
        if let c = currentChapter { flash(shorten(c.title)) }
    }
    private func flash(_ s: String) { statusFlash = s }

    // MARK: - Key handling (vim-style state machine)

    /// Returns true if the key was consumed.
    func handleKey(characters: String, isReturn: Bool, isEscape: Bool, isBackspace: Bool) -> Bool {
        if commandMode {
            return handleCommandKey(characters: characters, isReturn: isReturn,
                                    isEscape: isEscape, isBackspace: isBackspace)
        }
        guard let ch = characters.first, characters.count == 1 else {
            // Non-character keys we still want (space arrives as " ").
            return false
        }

        // Count prefix: digits accumulate (leading 0 only if a count exists).
        if ch.isNumber, !(ch == "0" && pendingCount == nil) {
            let digit = Int(String(ch)) ?? 0
            pendingCount = (pendingCount ?? 0) * 10 + digit
            return true
        }

        // `gg` handling.
        if ch == "g" {
            if pendingG { pendingG = false; pendingCount = nil; gotoStart() }
            else { pendingG = true }
            return true
        }
        let wasG = pendingG
        pendingG = false

        switch ch {
        case " ":  togglePlay()
        case "l":  stepWord(consumeCount())
        case "h":  stepWord(-consumeCount())
        case "j":  nextSentence(consumeCount())
        case "k":  prevSentence(consumeCount())
        case "]":  nextParagraph(consumeCount())
        case "[":  prevParagraph(consumeCount())
        case "}":  nextChapter(consumeCount())
        case "{":  prevChapter(consumeCount())
        case "G":
            if let n = pendingCount { pendingCount = nil; gotoWord(n) } else { gotoEnd() }
        case ">":  _ = consumeCount(); adjustWPM(25)
        case "<":  _ = consumeCount(); adjustWPM(-25)
        case "m":  showMinimap.toggle()
        case "q":  closeWindow()
        case ":":  enterCommandMode()
        default:
            _ = wasG  // 'g' followed by an unhandled key: swallow quietly.
            return false
        }
        return true
    }

    private func enterCommandMode() {
        commandMode = true
        commandBuffer = ""
        pendingCount = nil
    }

    private func handleCommandKey(characters: String, isReturn: Bool,
                                  isEscape: Bool, isBackspace: Bool) -> Bool {
        if isEscape { commandMode = false; commandBuffer = ""; return true }
        if isReturn { runCommand(commandBuffer); commandMode = false; commandBuffer = ""; return true }
        if isBackspace {
            if !commandBuffer.isEmpty { commandBuffer.removeLast() } else { commandMode = false }
            return true
        }
        if let ch = characters.first, characters.count == 1, !ch.isNewline {
            commandBuffer.append(ch)
            return true
        }
        return true
    }

    /// `:q` quit · `:m`/`:minimap` toggle map · `:s N`/`:wpm N` speed ·
    /// `:N%` goto percent · `:N` goto word.
    private func runCommand(_ raw: String) {
        let cmd = raw.trimmingCharacters(in: .whitespaces).lowercased()
        guard !cmd.isEmpty else { return }

        if cmd == "q" { closeWindow(); return }
        if cmd == "quit" { NSApp.terminate(nil); return }   // :quit fully exits
        if cmd == "m" || cmd == "minimap" { showMinimap.toggle(); return }

        if cmd.hasPrefix("wpm") || cmd.hasPrefix("s") {
            let digits = cmd.filter(\.isNumber)
            if let n = Int(digits) { wpm = max(60, min(1000, n)); flash("\(wpm) wpm"); if !isPaused { scheduleNext() } }
            return
        }
        if cmd.hasSuffix("%"), let p = Double(cmd.dropLast()) {
            gotoPercent(p); return
        }
        if let n = Int(cmd) { gotoWord(n); return }
    }

    // MARK: - Per-file position persistence

    private func positionKey(for url: URL) -> String { "position::" + url.path }
    private func savedPosition(for url: URL) -> Int { defaults.integer(forKey: positionKey(for: url)) }
    private func savePosition() {
        guard let url = currentURL else { return }
        defaults.set(index, forKey: positionKey(for: url))
    }
    private func clearPosition() {
        guard let url = currentURL else { return }
        defaults.removeObject(forKey: positionKey(for: url))
    }

    private func stopTimer() { timer?.invalidate(); timer = nil }
}
