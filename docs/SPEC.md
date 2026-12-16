# Vvardenfell.NL — Design Specification

> Dutch language-learning mod for *The Elder Scrolls III: Morrowind* running on **OpenMW**.
> Sister project of [Speurtocht.NL](https://github.com/emergencepathways/NLQuest) (WoW) and
> [Praatje.NL](https://github.com/emergencepathways/Praatje.NL) (Stardew Valley).

Status: **v0 spec — Phase 0 (technical spike) not started.** Last updated: 2026-12-16.

---

## 1. Decisions already made

| Topic | Decision |
|---|---|
| Repo | `emergencepathways/Vvardenfell.NL`, **public** |
| Where it's built | Owner's Linux Mint laptop via Orca / Claude Code |
| Game | Morrowind GOTY (Morrowind + Tribunal + Bloodmoon), played on OpenMW |
| v1 scope | **Base game only.** Tribunal and Bloodmoon are later batches |
| Text coverage | All quest/journal text, all NPC dialogue, all books and scrolls |
| Grading | **Hybrid.** Dialogue and quests get *one* Dutch version, graded by the content's level. Books (vanilla and our Dutch stories) get **four** versions (A1, A2, B1, B2), shown according to the character's level |
| Display | All three, each toggleable: (1) Dutch in the game's own windows, (2) separate reader panel with an optional English column, (3) English on hover or with a held key |
| Word list | Click a word → definition → add to the word list → synced to Anki deck **`Vvardenfell.NL`** (new deck), plus a `.txt` export |
| Birthsign questions | **Made in advance** by an offline script from a book the owner uploads (no AI calls while playing) |
| Birthsign outcome | To **all 8 attributes and all 27 skills**, until the next check: **3/3 correct → +10**, **2/3 → +5**, **0–1/3 → 0**, **skip → −5**. Replaced (not stacked) at each check. **No cap**: stats may go above 100 |
| Book quizzes | Pass = **2 of 3** |
| Flashcards | The game's own Morrowind-themed set comes first; the player can then choose extra (backup) sets, including their own |
| Excerpt book | Any player can add their own book by dropping it into a folder (later: an "Add book" button in the helper app). The owner adds an ebook |
| Topic keywords | Stay English (see F1) |

---

## 2. Target platform and hard constraints

- **Engine:** OpenMW **0.51.x** (current stable, June 2026). Install the **Flatpak** (`org.openmw.OpenMW`); Linux Mint's own repo version is too old for the Lua features below.
- **Hardware:** Dell Latitude 5450, Intel Core Ultra 7 165U with built-in Meteor Lake graphics. No performance concern for Morrowind, but keep the Lua UI light (no per-frame layout rebuilds).
- **Lua is Lua 5.1 (LuaJIT)** with a few 5.2/5.3 extras such as the `utf8` library. No DLLs, no `io`, **no network, no writing arbitrary files.**
  → Everything that talks to the outside world (Anki, exports) goes through the **helper app** (§5.3).
  → Everything the game needs (translations, quizzes, excerpts, flashcards) is **generated before play** into the mod's data files.

### OpenMW features we rely on (verified in the 0.51 docs; re-check in Phase 0)

| Need | OpenMW feature |
|---|---|
| Know which dialogue line was just shown | Event **`DialogueResponse`** sent to the player script, with `actor`, `type` (`greeting`/`journal`/`persuasion`/`topic`/`voice`), `recordId`, `infoId` |
| Know which book or scroll is open | Event **`UiModeChanged`** with `oldMode`, `newMode`, `arg` (the book being read in `Book` mode) |
| Pause the game for a check or flashcards | `world.pause(tag)` / `world.unpause(tag)` (global script); `world.getPausedTags()` |
| Intercept "use" of our scrolls from the inventory | Interface **`ItemUsage`**: `addHandlerForType` / `addHandlerForObject`. Returning `false` skips the default behaviour. **Limitation:** it only covers use from the inventory, not quick keys or MWScript |
| Custom windows | `openmw.ui` + `I.MWUI` templates (player script) |
| Persist progress | `onSave` / `onLoad` and `openmw.storage` |
| Read our data files | `require()` of generated Lua modules; `openmw.vfs` for raw files |
| Create new records | Our content plugin (`.omwaddon`). The new `openmw.content` load context is **work in progress** and has no birthsign or dialogue support, so we don't depend on it |

---

## 3. Architecture

```
                ┌───────────────────────────── build time (Python, Linux) ─────────────────────────────┐
 Morrowind.esm ─┤ tes3conv → work/english/*.json → batches → AI translation (graded) → owner review     │
                │       → data/translations/** (Dutch only, committed)                                  │
                │       → tools/build_plugin.py  → plugin/Vvardenfell.NL.omwaddon                       │
                │       → tools/build_lua_data.py → scripts/vvnl/data/*.lua (books A1–B2, quizzes, ...) │
 private/ book ─┤ tools/excerpt_builder.py → private/generated/excerpts.lua (never committed)           │
                └───────────────────────────────────────────────────────────────────────────────────────┘

                ┌───────────────────── play time ─────────────────────┐
 OpenMW 0.51 ───┤ Vvardenfell.NL.omwaddon  (Dutch dialogue/journal/   │
                │   books, new items, birthsign, skill flags cleared)  │
                │ Lua: global.lua  (pause, item use, rewards)          │
                │      player.lua  (UI, reader, timers, stats, words)  │──print("[VVNL] …")──► openmw.log
                └──────────────────────────────────────────────────────┘                               │
                                                                        tools/anki_sync.py (tails log) ◄┘
                                                                          → AnkiConnect → deck Vvardenfell.NL
                                                                          → exports/wordlist.txt
```

### 3.1 Content plugin (`Vvardenfell.NL.omwaddon`)
Generated, never hand-edited, and **not committed**: it's built from `data/` and attached to GitHub Releases.
- **DIAL/INFO** text replaced with Dutch: greetings, topics, journal entries.
- **BOOK** text replaced with the book's **base** Dutch version (the reader panel shows the level-appropriate version, §4.3).
- **Skill flag cleared** on every vanilla skill book, so the engine no longer grants +1 on opening. Our Lua grants it after the quiz (§4.4).
- **New records:** Dutch story books and scrolls, flashcard scrolls, the birthsign **"De Lezer"** with a harmless ability spell (the real effect is applied in Lua).
- Item names stay **English in v1** (not in scope).

### 3.2 Lua scripts (`scripts/vvnl/`)
| File | Context | Role |
|---|---|---|
| `global.lua` | GLOBAL | Pause/unpause on request; `ItemUsage` handlers for flashcard scrolls; grants items |
| `player.lua` | PLAYER | Event wiring, settings, save/load, birthsign timer, stat modifiers, word log |
| `ui/reader.lua` | PLAYER | Reader panel: Dutch, optional English column, clickable words, quiz button |
| `ui/flashcards.lua` | PLAYER | Flashcard session window |
| `ui/check.lua` | PLAYER | Birthsign excerpt-and-questions window |
| `cefr.lua` | shared | Level → CEFR band mapping |
| `data/*.lua` | shared | **Generated** data modules (do not edit by hand) |

### 3.3 Helper app (`tools/anki_sync.py`)
- Tails `openmw.log` for lines starting with `[VVNL-WORD]`.
- Creates the deck `Vvardenfell.NL` and note type if they're missing; adds notes through **AnkiConnect** (`http://127.0.0.1:8765`), with duplicates checked.
- Appends to `exports/wordlist.txt` (tab-separated: dutch, english, example, source, timestamp).
- Runs in a terminal next to the game, or as a `systemd --user` service. If Anki is closed, it queues and retries.

---

## 4. Features and acceptance criteria

### F1 — Dutch in the game's own windows
- Dialogue, greetings, journal entries, books and scrolls show Dutch.
- **Topic keywords** (the clickable blue words in conversations and the topic list on the right of the dialogue window) stay **English**. Translating them breaks the game's own scripts (`AddTopic`) and compatibility with other mods. When a topic is a proper noun (Vivec, Balmora), keep that word unchanged in the Dutch sentence so the link survives.
- ✅ Done when: a new game in Seyda Neen shows Dutch for every greeting and topic answer of every NPC in town, the journal, and every book in the census office.

### F2 — Reader panel (NLQuest-style)
- Opens automatically on a `DialogueResponse` or when a book or scroll opens (`UiModeChanged`), or with a hotkey (default **`N`**).
- Shows the Dutch line, plus an **English column** that can be switched on and off.
- **Hover English:** hold a key (default **Left Alt**) to show the English original under each line.
- **Click a word** → popup with lemma, part of speech and English meaning (from the prebuilt dictionary in `data/dictionary/`), plus a **[+ Woordenlijst]** button → logged for Anki together with the sentence it came from.
- Keeps a **history** of the last 30 dialogue lines so earlier ones can still be clicked.
- ✅ Done when: clicking "dagelijks" in a Seyda Neen line adds a note to the Anki deck within 5 s (Anki open, helper running).

### F3 — Graded text (A1 → B2) by character level
Default bands (configurable in settings):

| Character level | Band shown in books | Cap for dialogue/quest translation |
|---|---|---|
| 1–5 | A1 | A1–A2 |
| 6–12 | A2 | A2 |
| 13–20 | B1 | B1 |
| 21+ | B2 | B2 (never above) |

- **Dialogue and quests (one version):** each INFO record gets a band from its **content tier**: the quest's intended level, the faction rank it requires, or the region it belongs to. Translation targets that band, as in Speurtocht.NL.
- **Books (four versions):** `data/translations/books/<book_id>.yaml` holds `A1`, `A2`, `B1`, `B2` texts. The reader shows the band for the current level. The native window shows `base_band` (default A2).
- **Same rule as Speurtocht.NL:** translations simplify but **add nothing that isn't in the English**.

### F4 — Valuable books grant a skill only after a Dutch quiz
- **Rule:** any book with **value > 50** has a **reward skill**:
  - vanilla skill books → their original skill;
  - other books → a skill assigned in `data/translations/books/<id>.yaml` (`reward_skill`), suggested by the pipeline from the book's topic and confirmed by the owner.
- Reward requires (a) the book read **in the reader panel in Dutch** (scrolled to the end), then (b) a quiz of **3 multiple-choice questions in Dutch**, with **pass = 2 of 3** (configurable).
- Fail → retry after 1 in-game hour, with questions shuffled. Pass → **+1** to the skill, once per book per character. The book is recorded in `vvnl_readBooks`.
- ✅ Done when: reading *The Gold Ribbon of Merit* in Dutch and passing the quiz gives +1 Light Armor, and opening it in the native window alone gives nothing.

### F5 — Dutch stories (new books and scrolls)
- Original short Dutch texts about Dutch culture, history and daily life (e.g. *Sinterklaas in Vvardenfell*, *De Afsluitdijk*, *Koningsdag*), written in A1–B2 versions in the same format as F3.
- Each has `bonus` defined in its data file, for example `{ skill = "speechcraft", amount = 2 }` or `{ attribute = "intelligence", amount = 1 }`, applied **after the read-and-quiz flow (F4)**.
- Where they're found: bookseller stock and a few placed copies. v1 places one in Seyda Neen and two in Balmora.

### F6 — Flashcard scrolls ("Geheugenrol")
- Using the scroll from the inventory (`ItemUsage` handler) → the game pauses → the flashcard window opens.
- Each scroll references a **set** in `data/flashcards/<set>.yaml` (Dutch, English, optional example).
- **Set order:** the game's own **Morrowind-themed set** for that scroll comes first (e.g. *Op reis in Vvardenfell*: travel, money, weapons, weather). After finishing it once, the player can pick **backup sets** for that scroll from a list: the public A1 sets in `data/flashcards/` plus any personal sets in `private/flashcards/` (e.g. textbook chapters), which are only visible on the player's own machine.
- Card loop: show Dutch → reveal → the player marks **[Begrepen]** or **[Nog niet]**. Cards come back in a shuffled queue. Each term must reach **2 "Begrepen" marks** (they don't need to be in a row). The session ends when every term reaches 2.
- On completion → the bonus defined on the scroll is applied, and the scroll is **consumed** (configurable). Quitting midway saves progress on that scroll.
- ✅ Done when: a 10-term set needs ≥ 20 "Begrepen" clicks, then applies its bonus once.

### F7 — Birthsign "De Lezer" (The Reader)
- Chosen at character creation (a new BSGN record).
- **Timer:** **45 minutes of unpaused play** (counted in `onUpdate`, so menus and paused time don't count). Saved in the game save.
- **Check:** the game pauses → the next **excerpt** from the owner's uploaded book (sequential, bookmarked) → **3 multiple-choice questions in Dutch** about it.
- **Outcomes** (all 8 attributes and all 27 skills, until the next check):
  - **3/3 correct → +10**
  - **2/3 correct → +5**
  - **0–1/3 correct → 0** (any previous modifier is removed)
  - **Skip** (the [Overslaan] button) → **−5**
  - No cap: values may go above 100.
- Applied as a **modifier** on each stat (not the base value), tracked in save data, and fully removed or replaced at the next check, so it never stacks.
- Words in the excerpt are clickable (same as F2).
- Excerpts aren't graded (they're the owner's real book). The pipeline picks passages of about 150–300 words.

### F8 — Word list → Anki
- Note fields: `Nederlands`, `Engels`, `Zin` (example sentence), `Bron` (book, NPC or quest), `Niveau` (band).
- Deck **`Vvardenfell.NL`**. Card templates: Dutch → English and English → Dutch.
- In-game word list window (hotkey **`W`**): shows the session's saved words and lets you remove mistakes.

---

## 5. Data formats

### 5.1 Dialogue (`data/translations/dialogue/<batch>.yaml`)
```yaml
- info_id: "1234567891234512345"     # INFO record ID from tes3conv
  topic: "little advice"
  band: A2
  nl: "Wees voorzichtig in Seyda Neen. Niet iedereen is eerlijk."
  status: reviewed                     # draft | reviewed
```
English **is not stored in this repo** (see §7). The reader's English column reads from the game's own records at runtime.

### 5.2 Books (`data/translations/books/<book_id>.yaml`)
```yaml
id: bk_goldribbonofmerit
value: 75
reward_skill: lightarmor              # vanilla skill book → original skill
base_band: A2
text:
  A1: "…"
  A2: "…"
  B1: "…"
  B2: "…"
quiz:
  - q: "Waarom krijgt de soldaat het lint?"
    options: ["…", "…", "…", "…"]
    answer: 2
```

### 5.3 Stories and flashcards
`data/stories/<id>.yaml` uses the book format plus `bonus`. `data/flashcards/<set>.yaml` contains `terms: [{nl, en, zin}]`.

### 5.4 Birthsign excerpts (private, any player)
- **v1 (folder):** the player drops an **EPUB, PDF or TXT** into `private/books/` and runs
  `python tools/excerpt_builder.py split private/books/<file>`, then fills in the questions (AI-assisted), then runs
  `python tools/excerpt_builder.py lua`. Output `private/generated/excerpts.lua` is loaded by the game and **never committed**.
- **v2 (interface):** the helper app gets an **"Boek toevoegen"** window. You pick a file, it splits it, generates the questions with the player's own AI API key, and installs the result.
- Several books can be installed. The birthsign check works through them in order and remembers its place.

---

## 6. Translation pipeline (carried over from Speurtocht.NL)

1. `tes3conv Morrowind.esm work/english/morrowind.json`
2. `tools/make_batches.py` splits the text by region or quest line into batches of about 300 INFO records and assigns bands.
3. AI translation per batch, with the rules in `CLAUDE.md` → `data/translations/...` with `status: draft`.
4. The owner spot-checks → `reviewed`. Each batch is merged through its own branch and PR, with notes on what was added, changed or corrected.
5. `tools/build_plugin.py` and `tools/build_lua_data.py` → test in game → tag a release.

---

## 7. Public repo: what must never be committed

- `work/`: extracted **English** game text (Bethesda's copyright).
- `plugin/*.omwaddon`: build output (attached to Releases instead).
- `private/`: the owner's uploaded books, excerpts, textbook flashcards (Home in on Holland, Nederlands in actie, Persoonlijke basiszorg): **copyrighted third-party material.**
- `exports/`: the personal word list.

The Dutch translations of Morrowind text are a fan translation, distributed the same way as existing translation mods. Bethesda generally allows non-commercial mods, but the repo should carry a clear "fan project, not affiliated, requires a legally owned copy" notice. **Never** sell or paywall it.

---

## 8. Roadmap

| Phase | Deliverable | Exit criteria |
|---|---|---|
| **0 — Spike** | Prove every engine assumption in §2 | Checklist in §9 all ✅ on OpenMW 0.51 Flatpak |
| **1 — Seyda Neen slice** | F1–F4, F6, F7, F8 working for one town: all Seyda Neen dialogue, 3 books ×4 bands, 1 Dutch story, 1 flashcard scroll, birthsign with a **public-domain** test text | Owner plays the first hour fully in Dutch and Anki receives the clicked words |
| **2 — Balmora + early main quest** | Batch pipeline running end to end | 2 batches reviewed and merged with PR notes |
| **3 — Full base game** | All base-game dialogue, journal and books | Release `v1.0.0` |
| **4 — Tribunal, then Bloodmoon** | Expansion batches | `v1.1`, `v1.2` |

---

## 9. Phase 0 spike checklist

- [ ] OpenMW 0.51 Flatpak runs Morrowind GOTY on the laptop; find the `openmw.log` and `openmw.cfg` paths
- [ ] `DialogueResponse` fires for greetings and topics; `infoId` resolves to the Dutch text via `core.dialogue` records
- [ ] `UiModeChanged` gives the book object in `Book`/`Scroll` mode; our reader can open beside it (or replace it via `I.UI`)
- [ ] `world.pause('vvnl')` / `world.unpause('vvnl')` from a global script, triggered by a player event
- [ ] `ItemUsage.addHandlerForType(types.Book, …)` intercepts our flashcard scroll and returns `false`
- [ ] Writing attribute and skill **modifiers** on the player from the player script persists across save and load
- [ ] Reading the player's birthsign ID from Lua (`types.Player` API)
- [ ] `print('[VVNL-WORD] …')` lines appear in `openmw.log` in real time (helper can tail them)
- [ ] `tes3conv` round trip: esm → json → modified json → `.omwaddon` loads in OpenMW
- [ ] A clickable-word layout in `openmw.ui` (flex rows of text widgets) stays smooth for a 300-word page

---

## 10. Resolved questions (2026-12-16)

1. **Topic keywords** stay English. A possible extra later: Dutch translations of topic names shown in the reader panel.
2. **Pass marks:** books 2/3. Birthsign 3/3 → +10, 2/3 → +5, 0–1/3 → 0, skip → −5.
3. **Stat caps:** none. Stats may exceed 100.
4. **Flashcards:** the game-specific set first, then the player chooses backup sets.
5. **Excerpt book:** any player can add one (folder now, an interface later). The owner adds an ebook.
