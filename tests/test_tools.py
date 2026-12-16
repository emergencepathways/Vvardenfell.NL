"""Tests for tools/ (no Anki or game needed). Run: python tests/test_tools.py"""
import json, sys, tempfile, zipfile
from pathlib import Path
ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))
import anki_sync, excerpt_builder as eb

# anki_sync.parse_line: OpenMW log prefixes are tolerated
w = anki_sync.parse_line("[12:00:01.123 I] L@0x1[scripts/vvnl/player.lua]:\t[VVNL-WORD]\tdagelijks\tdaily\tIk werk dagelijks.\tfargoth\tA2\n")
assert w == {"Nederlands": "dagelijks", "Engels": "daily", "Zin": "Ik werk dagelijks.", "Bron": "fargoth", "Niveau": "A2"}, w
assert anki_sync.parse_line("[VVNL] birthsign check due") is None
assert anki_sync.parse_line("[VVNL-WORD]\t\t") is None
assert anki_sync.parse_line("[VVNL-WORD]\thuis")["Engels"] == ""

# excerpt_builder: EPUB → chunks of 150–300 words at paragraph ends
with tempfile.TemporaryDirectory() as d:
    ep = Path(d) / "t.epub"
    para = " ".join(["woord"] * 60)
    body = "".join(f"<p>{para} {i}</p>" for i in range(20))
    with zipfile.ZipFile(ep, "w") as z:
        z.writestr("META-INF/container.xml", '<rootfile full-path="OEBPS/c.opf"/>')
        z.writestr("OEBPS/c.opf", '<item id="ch1" href="ch1.xhtml"/><itemref idref="ch1"/>')
        z.writestr("OEBPS/ch1.xhtml", f"<html><body>{body}</body></html>")
    paras = eb.epub_paragraphs(ep)
    assert len(paras) == 20
    chunks = eb.chunk(paras)
    sizes = [len(c.split()) for c in chunks]
    assert all(150 <= s <= 310 for s in sizes), sizes
    assert sum(sizes) == sum(len(p.split()) for p in paras)
assert eb.lua_str('a "b"\nc') == '"a \\"b\\"\\nc"'
print("All tool tests passed; chunk sizes:", sizes)
