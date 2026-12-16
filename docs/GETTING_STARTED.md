# Getting started with Orca (Linux Mint)

About 30–45 minutes the first time. Do the steps in order.

## Step 1: Install the basics (Terminal, once)
```bash
sudo apt update
sudo apt install -y git gh python3-venv poppler-utils flatpak
gh auth login                     # choose GitHub.com → HTTPS → log in with browser
```

## Step 2: Install Claude Code (Terminal, once)
```bash
curl -fsSL https://claude.ai/install.sh | bash
claude                            # first run: log in with your Claude account, then type /exit
```

## Step 3: Install Orca
1. Download **orca-linux.AppImage** from https://github.com/stablyai/orca/releases/latest
2. Make it runnable and start it:
```bash
chmod +x ~/Downloads/orca-linux.AppImage
~/Downloads/orca-linux.AppImage
```
(Optional: move it to `~/Applications/` and add a menu shortcut.)

## Step 4: Put the project on GitHub (Terminal, once)
```bash
mkdir -p ~/Projects && cd ~/Projects
unzip ~/Downloads/Vvardenfell.NL.zip
cd Vvardenfell.NL
git init -b main && git add . && git commit -m "Scaffold: spec, CLAUDE.md, Lua skeleton, tools"
gh repo create emergencepathways/Vvardenfell.NL --public --source=. --push \
  --description "Learn Dutch while you play Morrowind (OpenMW mod)"
```

## Step 5: Install OpenMW 0.51 (Flatpak, once)
```bash
flatpak install -y flathub org.openmw.OpenMW
flatpak run org.openmw.OpenMW
```
In the launcher's first-run wizard, point it at your Morrowind **Data Files** folder and import the settings. Start a new game once to check it runs, then quit.

## Step 6: Python tools and Anki (once)
```bash
cd ~/Projects/Vvardenfell.NL
python3 -m venv .venv && source .venv/bin/activate
pip install pyyaml lupa
python tests/test_lua.py && python tests/test_tools.py    # both should say "passed"
```
- **tes3conv:** download the Linux file from https://github.com/Greatness7/tes3conv/releases, then
  `chmod +x tes3conv && mv tes3conv ~/.local/bin/`
- **Anki:** Tools → Add-ons → Get Add-ons → code **2055492159** (AnkiConnect) → restart Anki.

## Step 7: Open the project in Orca
1. In Orca, **add a project** and choose `~/Projects/Vvardenfell.NL`.
2. Start a new **Claude Code** agent in it (Orca creates its own worktree/branch for the agent).
3. Paste this as the first message:

> Read CLAUDE.md and docs/SPEC.md. We're starting **Phase 0** (SPEC §9).
> First write `tools/dev_install.sh`, which adds this repo as a data folder in my OpenMW Flatpak `openmw.cfg`
> and enables `Vvardenfell.NL.omwscripts`. Then work through the §9 checklist **one item at a time**:
> write the smallest test, tell me exactly what to do in the game, and tick the item off once I confirm.
> Use short sessions and commit after each ticked item.

## Step 8: Each play/test session
```bash
# Terminal 1: word sync (Anki must be open)
cd ~/Projects/Vvardenfell.NL && source .venv/bin/activate
python tools/anki_sync.py --log ~/.var/app/org.openmw.OpenMW/config/openmw/openmw.log
# Terminal 2 (or the menu): start the game
flatpak run org.openmw.OpenMW
```
(Phase 0 confirms the exact log path.)

## Step 9: Adding your ebook for the birthsign
```bash
mkdir -p private/books && cp ~/Downloads/<jouw-boek>.epub private/books/
python tools/excerpt_builder.py split private/books/<jouw-boek>.epub
```
Then ask the Orca agent: *"Fill in the questions in private/generated/excerpts.json following its prompt, then run `python tools/excerpt_builder.py lua`."*
`private/` is never uploaded to GitHub.

## Tips
- One Orca agent per feature or batch (e.g. "Phase 0", "Seyda Neen translations"). When it's done, merge its branch and close it.
- If an agent goes off track, stop it and start a fresh one. CLAUDE.md gives every new agent the full context.
