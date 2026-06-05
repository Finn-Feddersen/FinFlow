import SwiftUI
import Foundation

/// Drives the RSVP reading loop: holds the word stream, advances on a timer,
/// handles speed/pause, dwell-time tuning, and per-file position persistence.
@MainActor
final class ReaderModel: ObservableObject {

    @Published private(set) var words: [String] = []
    @Published private(set) var index: Int = 0
    @Published private(set) var isPaused: Bool = true
    @Published private(set) var finished: Bool = false
    @Published private(set) var fileName: String = ""
    @Published var wpm: Int = 300

    private var timer: Timer?
    private var currentURL: URL?
    private let defaults = UserDefaults.standard

    // MARK: - Derived display state

    var currentWord: String {
        guard index < words.count else { return "" }
        return words[index]
    }

    var currentSplit: ORP.Split { ORP.split(currentWord) }

    var statusLine: String {
        guard !words.isEmpty else { return "" }
        var s = "\(index + 1) / \(words.count)  •  \(wpm) wpm"
        if finished { s += "  •  DONE" }
        else if isPaused { s += "  •  PAUSED" }
        return s
    }

    var hasDocument: Bool { !words.isEmpty }

    // MARK: - Loading

    func load(url: URL) {
        stopTimer()
        let extracted = PDFExtractor.words(from: url)
        guard !extracted.isEmpty else { return }

        words = extracted
        currentURL = url
        fileName = url.lastPathComponent
        finished = false
        isPaused = true

        // Resume where the reader left off in this file, if anything was saved.
        let saved = savedPosition(for: url)
        index = (saved < words.count) ? saved : 0
    }

    // MARK: - Controls

    func toggle() {
        guard hasDocument else { return }
        if finished { restart(); return }

        isPaused.toggle()
        if isPaused {
            stopTimer()
            savePosition()
        } else {
            scheduleNext()
        }
    }

    func adjustWPM(_ delta: Int) {
        wpm = max(60, min(1000, wpm + delta))
        if !isPaused { scheduleNext() } // re-time the in-flight word at the new speed
    }

    func restart() {
        stopTimer()
        index = 0
        finished = false
        isPaused = true
        savePosition()
    }

    // MARK: - Advancement

    private func scheduleNext() {
        stopTimer()
        guard !isPaused, index < words.count else { return }
        let interval = delay(for: currentWord)
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: false) { [weak self] _ in
            Task { @MainActor in self?.advance() }
        }
    }

    private func advance() {
        guard !isPaused else { return }
        if index < words.count - 1 {
            index += 1
            scheduleNext()
        } else {
            isPaused = true
            finished = true
            stopTimer()
            clearPosition() // reached the end — start fresh next time
        }
    }

    /// Seconds to display a word. Base cadence is `60 / wpm`; long words and
    /// sentence-ending punctuation dwell longer, which aids comprehension.
    private func delay(for word: String) -> TimeInterval {
        let base = 60.0 / Double(wpm)
        var factor = 1.0

        let coreLength = word.reduce(into: 0) { count, c in
            if c.isLetter || c.isNumber { count += 1 }
        }
        if coreLength > 8 {
            factor += Double(coreLength - 8) / 4.0 * 0.5
        }

        if let last = word.last(where: { !$0.isWhitespace }) {
            if ".?!".contains(last) { factor += 1.0 }
            else if ",;:".contains(last) { factor += 0.5 }
        }

        return base * factor
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    // MARK: - Per-file position persistence

    private func positionKey(for url: URL) -> String { "position::" + url.path }

    private func savedPosition(for url: URL) -> Int {
        defaults.integer(forKey: positionKey(for: url))
    }

    private func savePosition() {
        guard let url = currentURL else { return }
        defaults.set(index, forKey: positionKey(for: url))
    }

    private func clearPosition() {
        guard let url = currentURL else { return }
        defaults.removeObject(forKey: positionKey(for: url))
    }
}
