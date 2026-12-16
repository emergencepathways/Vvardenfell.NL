#!/usr/bin/env python3
"""Vvardenfell.NL helper: tail openmw.log and sync clicked words to Anki (SPEC §3.3, §F8).

Reads lines written by scripts/vvnl/player.lua:
    [VVNL-WORD]<TAB>nl<TAB>en<TAB>sentence<TAB>source<TAB>band

For each new word it:
  * adds a note to the deck `Vvardenfell.NL` through AnkiConnect (http://127.0.0.1:8765),
    creating the deck and note type the first time;
  * appends the word to exports/wordlist.txt (tab-separated).
If Anki isn't running, words are queued in exports/pending.jsonl and retried.

Usage:
    python tools/anki_sync.py --log ~/.var/app/org.openmw.OpenMW/config/openmw/openmw.log
"""
from __future__ import annotations

import argparse
import json
import sys
import time
import urllib.error
import urllib.request
from datetime import datetime
from pathlib import Path

DECK = "Vvardenfell.NL"
MODEL = "Vvardenfell.NL Woord"
FIELDS = ["Nederlands", "Engels", "Zin", "Bron", "Niveau"]
PREFIX = "[VVNL-WORD]"
ANKI_URL = "http://127.0.0.1:8765"

ROOT = Path(__file__).resolve().parent.parent
EXPORTS = ROOT / "exports"
WORDLIST = EXPORTS / "wordlist.txt"
PENDING = EXPORTS / "pending.jsonl"


def parse_line(line: str) -> dict | None:
    """Return a word dict for a [VVNL-WORD] log line, else None.

    OpenMW may prefix log lines (timestamp / script name), so search for the marker.
    """
    idx = line.find(PREFIX)
    if idx < 0:
        return None
    parts = line[idx:].rstrip("\r\n").split("\t")
    if len(parts) < 2 or not parts[1].strip():
        return None
    parts += [""] * (6 - len(parts))
    _, nl, en, zin, bron, niveau = parts[:6]
    return {"Nederlands": nl.strip(), "Engels": en.strip(), "Zin": zin.strip(),
            "Bron": bron.strip(), "Niveau": niveau.strip()}


def anki(action: str, **params):
    body = json.dumps({"action": action, "version": 6, "params": params}).encode()
    req = urllib.request.Request(ANKI_URL, body, {"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=5) as resp:
        data = json.load(resp)
    if data.get("error"):
        raise RuntimeError(data["error"])
    return data.get("result")


def ensure_deck_and_model() -> None:
    anki("createDeck", deck=DECK)
    if MODEL not in anki("modelNames"):
        anki("createModel", modelName=MODEL, inOrderFields=FIELDS, css=(
            ".card{font-family:sans-serif;font-size:22px;text-align:center}"
            ".zin{font-size:16px;color:#666;margin-top:12px}"), cardTemplates=[
            {"Name": "NL → EN",
             "Front": "{{Nederlands}}<div class=zin>{{Zin}}</div>",
             "Back": "{{FrontSide}}<hr id=answer>{{Engels}}<div class=zin>{{Bron}} · {{Niveau}}</div>"},
            {"Name": "EN → NL",
             "Front": "{{Engels}}",
             "Back": "{{FrontSide}}<hr id=answer>{{Nederlands}}<div class=zin>{{Zin}}</div>"},
        ])


def add_note(word: dict) -> bool:
    """Add to Anki; return True if added or a duplicate, False if Anki is unreachable."""
    try:
        anki("addNote", note={
            "deckName": DECK, "modelName": MODEL, "fields": word,
            "tags": ["vvardenfell-nl", word.get("Niveau") or "onbekend"],
            "options": {"allowDuplicate": False, "duplicateScope": "deck"},
        })
        return True
    except RuntimeError as e:
        if "duplicate" in str(e).lower():
            return True
        print(f"[anki] error: {e}", file=sys.stderr)
        return True  # don't retry forever on bad data
    except (urllib.error.URLError, ConnectionError, TimeoutError):
        return False


def export_txt(word: dict) -> None:
    EXPORTS.mkdir(exist_ok=True)
    with WORDLIST.open("a", encoding="utf-8") as f:
        f.write("\t".join([word[k] for k in FIELDS] + [datetime.now().isoformat(timespec="seconds")]) + "\n")


def queue(word: dict) -> None:
    EXPORTS.mkdir(exist_ok=True)
    with PENDING.open("a", encoding="utf-8") as f:
        f.write(json.dumps(word, ensure_ascii=False) + "\n")


def flush_pending() -> None:
    if not PENDING.exists():
        return
    words = [json.loads(l) for l in PENDING.read_text(encoding="utf-8").splitlines() if l.strip()]
    left = [w for w in words if not add_note(w)]
    if left:
        PENDING.write_text("".join(json.dumps(w, ensure_ascii=False) + "\n" for w in left), encoding="utf-8")
    else:
        PENDING.unlink()


def follow(path: Path):
    """Yield new lines appended to path; handles the log being recreated when OpenMW restarts."""
    while not path.exists():
        time.sleep(1)
    f = path.open("r", encoding="utf-8", errors="replace")
    f.seek(0, 2)
    inode = path.stat().st_ino
    while True:
        line = f.readline()
        if line:
            yield line
            continue
        time.sleep(0.5)
        try:
            if path.stat().st_ino != inode or path.stat().st_size < f.tell():
                f.close()
                f = path.open("r", encoding="utf-8", errors="replace")
                inode = path.stat().st_ino
        except FileNotFoundError:
            pass


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--log", required=True, type=Path, help="path to openmw.log")
    args = ap.parse_args()

    anki_ok = False
    try:
        ensure_deck_and_model()
        anki_ok = True
        flush_pending()
    except (urllib.error.URLError, ConnectionError, TimeoutError):
        print("[anki] Anki/AnkiConnect not reachable; words will be queued.", file=sys.stderr)

    print(f"Watching {args.log.expanduser()} … (Ctrl+C to stop)")
    for line in follow(args.log.expanduser()):
        word = parse_line(line)
        if not word:
            continue
        export_txt(word)
        if not anki_ok:
            try:
                ensure_deck_and_model()
                anki_ok = True
                flush_pending()
            except (urllib.error.URLError, ConnectionError, TimeoutError):
                pass
        if anki_ok and add_note(word):
            print(f"+ {word['Nederlands']} → {word['Engels']}")
        else:
            anki_ok = False
            queue(word)
            print(f"… queued {word['Nederlands']} (Anki offline)")


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        pass
