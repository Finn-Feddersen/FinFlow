# FinFlow

A macOS menu bar speed reader using RSVP (Rapid Serial Visual Presentation). Feed it a PDF and it flashes words one at a time at a set reading speed, with ORP (Optimal Recognition Point) highlighting to keep your eye anchored as words fly by.

Part of a small suite of open source macOS tools alongside [FinWave](https://github.com/finnfeddersen/FinWave) (local speech-to-text).

---

## What it does

- Accepts a PDF, extracts all text, splits into words
- Flashes words one at a time in a clean full-screen (later: resizable) window
- ORP highlighting: one letter per word is colored red at a fixed horizontal anchor — your eye never moves, only the words change around it
- Adjustable WPM (words per minute), pause/resume, quit

---

## Current state: Python prototype

A working Python/tkinter prototype exists in `speed_read.py`. It covers the full reading loop but is not the final app.

**What works:**
- PDF text extraction via `pypdf` (`read_pdf.py`)
- Word flashing with pause/resume (`speed_read.py`)
- Speed control (←/→ arrows, ±25 wpm, clamped 60–1000)
- Basic status display (word count, wpm, paused state)

**What is NOT yet in the prototype:**
- ORP highlighting (see algorithm below — ready to implement)
- Reading position persistence (resume where you left off)
- Window size/position persistence

The prototype is a reference implementation for porting to Swift. Do not spend time polishing it further.

---

## Final architecture: Swift macOS app

**Decision:** Build in Swift + SwiftUI. Python is not suitable for a distributed macOS menu bar app (notarization pain, no App Store path, non-native feel).

### Tech stack
| Layer | Technology | Why |
|---|---|---|
| Menu bar icon | `SwiftUI MenuBarExtra` | Native macOS 13+ API |
| Reader window | `SwiftUI Window` scene | Resizable, floats freely |
| PDF extraction | Apple `PDFKit` | Built-in, replaces pypdf cleanly |
| Persistence | `@AppStorage` / `UserDefaults` | Window geometry + reading position per file |
| Window polish | `FluidMenuBarExtra` (community pkg) | Fixes rough edges in Apple's MenuBarExtra |

### App structure
```
Menu bar icon
  └── click → toggle reader window (NSWindow, resizable)
                  ├── ORP word display (three-span layout)
                  ├── Status bar (word N of M, WPM)
                  └── Controls (space=pause, ←/→=speed, q=quit)
```

### Persistence
- Window size and position: saved on every resize/move, restored on next launch
- Reading position: saved per PDF file path on pause and quit, offered as "resume?" on reopen

---

## ORP Algorithm

Spritz never published their algorithm. The open-source community (OpenSpritz, Spray, Squirt) reverse-engineered it and converged on this:

**Core insight:** the Optimal Recognition Point sits ~30–35% into the word, slightly left of center. It is purely position-based — no linguistics, no letter frequency.

### Length-bucket implementation (recommended)
```python
def orp_index(word: str) -> int:
    """Returns 0-based index of the ORP letter."""
    n = len(word)
    if n <= 1:  return 0
    elif n <= 5:  return 1
    elif n <= 9:  return 2
    elif n <= 13: return 3
    else:         return 4  # cap for very long words
```

Examples: `cat` → index 1 (`a`), `reading` → index 2 (`a`), `algorithm` → index 2 (`g`), `presentation` → index 3 (`s`)

### Continuous approximation (smoother for tuning)
```python
idx = min(round((len(word) - 1) * 0.35), 4)
```

### Word splitting (for rendering)
```python
def split_word(word: str):
    i = orp_index(word)
    return word[:i], word[i], word[i+1:]  # prefix, pivot, suffix
```

### Rendering (HTML/CSS model — adapt for SwiftUI)
```html
<span class="pre">presen</span><span class="orp">t</span><span class="post">ation</span>
```
- Left span: right-aligned in a fixed-width column
- Center span: the ORP letter, colored red, at the fixed anchor column
- Right span: left-aligned

**Critical:** the red letter must stay at the same horizontal pixel position for every word. The words change around it — the eye stays still.

### Refinements
- **Punctuation:** compute ORP on the alphanumeric core only; trailing `,` or `.` doesn't shift the pivot
- **Long words (13+ chars):** consider splitting at syllable boundaries rather than flashing whole
- **Dwell time:** longer words and sentence-ending punctuation (`.?!`) get extra display time — adds ~1 slot per 4 chars over mean length. This improves comprehension more than the color does.

---

## ORP in the Python prototype

To implement ORP in `speed_read.py`, replace the single `word_label` with three side-by-side labels in a Frame:

```python
# Replace word_label with this in __init__:
self.word_frame = tk.Frame(root, bg="black")
self.word_frame.pack(expand=True)

font = ("Menlo", 64, "bold")  # monospaced for consistent alignment
self.pre_label  = tk.Label(self.word_frame, text="", font=font, fg="white", bg="black", anchor="e", width=7)
self.orp_label  = tk.Label(self.word_frame, text="", font=font, fg="red",   bg="black", anchor="center", width=1)
self.post_label = tk.Label(self.word_frame, text="", font=font, fg="white", bg="black", anchor="w", width=10)

for lbl in (self.pre_label, self.orp_label, self.post_label):
    lbl.pack(side=tk.LEFT)

# In show_word(), replace word_label.config with:
pre, pivot, post = split_word(self.words[self.index])
self.pre_label.config(text=pre)
self.orp_label.config(text=pivot)
self.post_label.config(text=post)
```

---

## File structure

```
FinFlow/
  speed_read.py     # Python prototype (RSVP reader, tkinter)
  read_pdf.py       # PDF text extraction utility (pypdf)
  page_25.pdf       # Test PDF (The Mind Illuminated, page 25)
  README.md         # This file
```

---

## Immediate next steps

1. **Initialize git repo** and push to GitHub as `finnfeddersen/FinFlow`
2. **Create Xcode project** — macOS App, SwiftUI, bundle ID `de.tanso.FinFlow` or similar
3. **Implement PDF extraction** with PDFKit (`PDFDocument`, iterate `PDFPage`, call `string`)
4. **Build the ORP word display** — three `Text` spans in an `HStack` with fixed anchor
5. **Wire up MenuBarExtra** — icon in menu bar, click opens/hides the reader window
6. **Add persistence** — `@AppStorage` for window frame, `UserDefaults` for position per PDF

---

## Resources

- [SwiftUI MenuBarExtra docs](https://developer.apple.com/documentation/swiftui/menubarextra)
- [FluidMenuBarExtra](https://github.com/lfroms/fluid-menu-bar-extra) — smoother window behavior
- [PDFKit docs](https://developer.apple.com/documentation/pdfkit)
- [OpenSpritz](https://github.com/abelardobello/openspritz) — ORP reference implementation
- [Spray](https://github.com/chaimpeck/spray) — another ORP reference
