import sys
import tkinter as tk
from pypdf import PdfReader

def extract_words(file_path: str) -> list[str]:
    parts = []
    with open(file_path, "rb") as f:
        for page in PdfReader(f).pages:
            parts.append(page.extract_text())
    text = "\n".join(parts).replace("\t", " ")
    return [w for w in text.split() if w]

class SpeedReader:
    def __init__(self, root: tk.Tk, words: list[str]):
        self.root = root
        self.words = words
        self.index = 0
        self.wpm = 300
        self.paused = True
        self._job = None

        root.title("Speed Reader")
        root.configure(bg="black")
        root.attributes("-fullscreen", True)
        
        self.word_label = tk.Label(
                root, text="", font=("Helvetica", 72, "bold"),
                fg="white", bg="black"
                )
        self.word_label.pack(expand=True)

        self.status_label = tk.Label(
                root, text="", font=("Helvetica", 16),
                fg="white", bg="black"
                )
        self.status_label.pack(pady=20)

        self.hint_label = tk.Label(
                root,
                text="SPACE pause/resume   <-/->   Q  quit",
                font=("Helvetica", 13), fg="#555555", bg="black"
                )
        self.hint_label.pack(pady=4)

        root.bind("<space>", self.toggle_pause)
        root.bind("<Left>", lambda e: self.adjust_wpm(-25))
        root.bind("<Right>", lambda e: self.adjust_wpm(25))
        root.bind("q", lambda e: root.destroy())
        root.bind("<Escape>", lambda e: root.destroy())

        self.show_word()

    def show_word(self):
        if self.index < len(self.words):
            self.word_label.config(text=self.words[self.index])
        self.status_label.config(
                text=f"{self.index + 1} / {len(self.words)}  •  {self.wpm} wpm"
                + ("  •  PAUSED" if self.paused else "")
                )
        
    def toggle_pause(self, _event=None):
        self.paused = not self.paused
        if self.paused:
            if self._job:
                self.root.after_cancel(self._job)
                self._job = None
        else:
            self.advance()
        self.show_word()

    def advance(self):
        if self.paused:
            return
        if self.index < len(self.words) - 1:
            self.index += 1
            self.show_word()
            delay = int(60_000 / self.wpm)
            self._job = self.root.after(delay, self.advance)
        else:
            self.paused = True
            self.status_label.config(text="Done!")

    def adjust_wpm(self, delta: int):
        self.wpm = max(60, min(1000, self.wpm + delta))
        self.show_word()

if __name__ == "__main__":
    if len(sys.argv) < 2:
        print("Usage: python3 speed_read.py <file.pdf>")
        sys.exit(1)

    words = extract_words(sys.argv[1])
    if not words:
        print("No text found in PDF.")
        sys.exit(1)

    root = tk.Tk()
    SpeedReader(root, words)
    root.mainloop()


