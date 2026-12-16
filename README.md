# Vvardenfell.NL 🇳🇱

**Learn Dutch while you play Morrowind.** A fan-made language-learning mod for [OpenMW](https://openmw.org).

- 🗨️ Dialogue, quests and books in Dutch, graded **A1 → B2** as your character levels up
- 📖 A reader panel with an optional English column; click any word to save it
- 🃏 Your saved words sync to an Anki deck (`Vvardenfell.NL`)
- 📜 Dutch stories and flashcard scrolls that reward your character only after you've *actually* learned something
- ⭐ A new birthsign, **De Lezer**: every 45 minutes the game pauses for a reading break with questions in Dutch

> Status: early development (Phase 0). See [`docs/SPEC.md`](docs/SPEC.md) for the full design and roadmap.

## Requirements
- A legally owned copy of *The Elder Scrolls III: Morrowind* (GOTY recommended)
- OpenMW **0.51** or newer
- Optional: [Anki](https://apps.ankiweb.net/) with the [AnkiConnect](https://ankiweb.net/shared/info/2055492159) add-on, and Python 3.11+ for word sync

## Install (once the first release is out)
1. Download `Vvardenfell.NL.omwaddon` and the `scripts` folder from Releases.
2. Add the folder as a data directory in the OpenMW launcher and enable `Vvardenfell.NL.omwaddon` and `Vvardenfell.NL.omwscripts`.
3. (Optional) Start `python tools/anki_sync.py` before playing.

## Sister projects
- [Speurtocht.NL](https://www.curseforge.com/wow/addons/speurtocht-nl): World of Warcraft quests in Dutch
- [Praatje.NL](https://github.com/emergencepathways/Praatje.NL): clickable Dutch in Stardew Valley

## Legal
Fan project, not affiliated with or endorsed by Bethesda Softworks or ZeniMax. Requires a legally owned copy of Morrowind. This repository contains no original game files and no English game text. Free and non-commercial.

Code: MIT License. Dutch translations and original Dutch stories: CC BY-NC-SA 4.0.
