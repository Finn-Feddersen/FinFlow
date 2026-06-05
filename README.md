# FinFlow

A macOS menu-bar **speed reader** using RSVP (Rapid Serial Visual Presentation). Feed it a PDF, Markdown file, or any selected text and it flashes one word at a time at a set pace, with **ORP (Optimal Recognition Point)** highlighting — one letter held at a fixed point so your eye stays still while the words flow past.

Part of a small suite of open-source macOS tools alongside [FinWave](https://github.com/finnfeddersen/FinWave) (local speech-to-text).

---

## Features

- **RSVP reader** — words flashed one at a time, 60–1000 wpm, with extra dwell time on long words and at sentence/paragraph boundaries (aids comprehension).
- **ORP highlighting** — the pivot letter is pinned to the horizontal center of the pane and colored, so your gaze never moves. See [ORP algorithm](#orp-algorithm).
- **Structure-aware navigation** — chapters (from the PDF outline, or a heading heuristic), paragraphs, and sentences are all navigable.
- **Minimap** — a togglable left panel: a whole-document progress bar with chapter ticks, beside a windowed tiny-text view of the current chapter (current word highlighted, headings tinted, auto-following as you read).
- **Vim-style keyboard control** — motion by word/sentence/paragraph/chapter, count prefixes, and a `:` command line. See [Keyboard](#keyboard).
- **Multiple formats** — PDF (via PDFKit), Markdown, and plain text. Markdown headings become chapters.
- **Read from anywhere** — Finder service for files, and a text-selection service that works in any app (including web pages).
- **Custom themes** — every color is editable by hex, with presets and a live preview.
- **Menu-bar resident** — no Dock icon; closing the reader window leaves the app in the menu bar.
- **Resume where you left off** — reading position is saved per file; window size/position persist across launches.

---

## Requirements

- macOS 15 (Sequoia) or later
- Swift 6 toolchain (Xcode 16+) to build

---

## Build & run

FinFlow is a Swift Package wrapped into a proper `.app` bundle (a bare SwiftPM executable can't become the active app, so keyboard input and focus only work from the bundle).

```bash
# from the repo root
./build_app.sh          # compiles and assembles FinFlow.app (ad-hoc signed)
open FinFlow.app        # launch — a book icon appears in the menu bar
```

For everyday use, drag `FinFlow.app` into `/Applications`. You only need `./build_app.sh` again after code changes.

> `swift build` / `swift run` work for compiling, but always launch via `open FinFlow.app` — not the bare binary.

To register the Finder/text **Services** (see below) after building:

```bash
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$(pwd)/FinFlow.app"
/System/Library/CoreServices/pbs -flush
```

---

## Usage

Click the **menu-bar icon** → **Open File…** (PDF / Markdown / text), or use one of the services below. Closing the reader window (`q`) returns to the menu bar; **Quit FinFlow** (⌘Q) exits fully.

### Keyboard

All control happens through the keyboard, vim-style. Hold a key to repeat; prefix a motion with a number for a count (e.g. `10l`, `3}`).

| Key | Action |
|---|---|
| `space` | Play / pause |
| `h` / `l` | Previous / next **word** |
| `j` / `k` | Next / previous **sentence** |
| `[` / `]` | Previous / next **paragraph** |
| `{` / `}` | Previous / next **chapter** |
| `gg` / `G` | Jump to start / end (`<count>G` → go to word *N*) |
| `<` / `>` | Speed −/+ 25 wpm (clamped 60–1000) |
| `m` | Toggle the minimap |
| `:` | Command line |
| `q` | Close the reader window (back to menu bar) |

**Command line** (`:`):

| Command | Action |
|---|---|
| `:120` | Go to word 120 |
| `:50%` | Go to 50% |
| `:wpm 400` / `:s 400` | Set speed |
| `:m` / `:minimap` | Toggle minimap |
| `:q` | Close window · `:quit` quit app |

### Open from Finder / anywhere (Services)

After building and registering (above), two services are available; assign shortcuts in **System Settings → Keyboard → Keyboard Shortcuts → Services** (give them *distinct* keys):

- **Read in FinFlow** — select a file in Finder → opens it. (Also available via right-click → Open With → FinFlow, or by dragging a file onto the app.)
- **Read Selection in FinFlow** — select text in *any* app (including a web page) → reads the selection.

### Themes

Menu-bar icon → **Theme Settings…** (or ⌘,). Edit any color by hex (background, word, ORP pivot, minimap accent/body/current-word/bar, panel), choose a preset (Classic Red, Amber, Nord, Paper), and preview live. Changes persist.

---

## ORP algorithm

The Optimal Recognition Point sits slightly left of a word's center; FinFlow holds it at a fixed screen position so the eye doesn't move. The pivot **letter** is chosen by word length:

```swift
func orpIndex(_ n: Int) -> Int {   // 0-based, on the alphanumeric core
    switch n {
    case ...1:  return 0
    case ...5:  return 1
    case ...9:  return 2
    case ...13: return 3
    default:    return 4            // cap for very long words
    }
}
```

Examples: `cat` → `a`, `reading` → `a`, `algorithm` → `g`, `presentation` → `s`. The index is computed on the **alphanumeric core**, so trailing punctuation (`word,`) doesn't shift the pivot.

**On the evidence:** this length-bucket rule matches the table in Spritz's patent (US20140016867A1), whose ratio `(position−1)/length` averages ~0.265. The patent cites real eye-movement research — the Optimal Viewing Position (O'Regan 1984) and Preferred Viewing Location (Rayner 1979; Brysbaert & Nazir) effects, which do show word recognition is best when fixating just left of center, shifting with length. **But** the rule is a heuristic, not a validated result: the patent itself interpolated most of the buckets, and the OVP/PVL studies concern natural fixation on static words, not a highlighted pivot in RSVP. So FinFlow follows the de-facto standard, which *approximates* (rather than proves) the science.

---

## Project layout

```
FinFlow/
  Package.swift              # SwiftPM executable (macOS 15+)
  build_app.sh              # builds FinFlow.app from the SwiftPM product
  Info.plist               # bundle config, document types, Services
  Sources/FinFlow/
    FinFlowApp.swift        # app, menu bar, settings scene, AppDelegate + Services
    ReaderModel.swift       # RSVP loop, navigation, vim key handling, persistence
    ReaderView.swift        # reader pane, layout, key routing
    ORPWordView.swift       # three-span ORP word rendering
    ORP.swift               # pivot-letter algorithm
    Document.swift          # structured document model + shared text helpers
    DocumentLoader.swift    # dispatch by file type
    PDFExtractor.swift      # PDF → Document (PDFKit, outline, paragraphs)
    MarkdownExtractor.swift # Markdown/text → Document
    Minimap.swift           # progress bar + chapter text window
    Theme.swift             # hex colors, presets, theme manager
    ThemeSettingsView.swift # settings UI
  speed_read.py            # original Python/tkinter prototype (reference only)
```

The Python prototype (`speed_read.py`) was the original reference implementation; the Swift app is the real product. Python isn't suitable for a distributed native macOS menu-bar app.

---

## Roadmap

- Cleaner web extraction (reader-mode / Readability, optional LLM cleanup) — the text-selection service is v1.
- Local HTML file support.
- Better paragraph detection in PDFs.
- Resume prompt on reopen ("continue at 41%?").

---

## Resources

- [SwiftUI MenuBarExtra](https://developer.apple.com/documentation/swiftui/menubarextra) · [PDFKit](https://developer.apple.com/documentation/pdfkit)
- ORP references: [OpenSpritz](https://github.com/abelardobello/openspritz), [Spray](https://github.com/chaimpeck/spray); O'Regan (1984) *Convenient Fixation Location Within Isolated Words*; Spritz patent US20140016867A1
