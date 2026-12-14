# LittleTurtle GW2

- World of Warcraft: Forever addon. Name given by the owner on 2026-12-14: "LittleTurtle Forever
  GW2". Folder, `.toc` and in-game name: `LittleTurtleGW2`. Owner: colsephiroth. Licence: MIT.
- A sister of LittleTurtle (github.com/colsephiroth/littleturtle), which stays Blizzard-native.
  The owner, 2026-12-14: "it'd be a separate addon but i'd think gw2 + spoken would be our base
  for that one".
- What it is (the owner, 2026-12-14): "an addon rollup for me that other people can use, the
  specific things in use right now are less relevant other than GW2 UI". So the CurseForge
  text is short, names GW2 UI and does not list the other addons or the settings. The README
  keeps the detail.
- Started 2026-12-14 as a skeleton. Nothing has been seen in game.

## Structure

```
LittleTurtleGW2.toc     manifest: Dependencies GW2_UI, SpokenAll
Core/                   LittleTurtle's core, copied on 2026-12-14 and renamed: Init, Events,
                        Database, Modules, Settings, Slash, Setup (features, ledgers, first run,
                        the pass after login), IntroWindow, Boot. Its comments still speak of
                        LittleTurtle's history (v1, v2, the baseline); none of that exists here.
Modules/AddonsData.lua  what is set in GW2 UI and Spoken (ns.addonsData)
Modules/Addons.lua      the one setup feature, key `addons`: LittleTurtle's prompt engine with
                        the prompts for GW2 UI and Spoken
docs/                   the CurseForge page text (description, one-line summary), the logo
tests/harness.py        mocked game, GW2 UI and Spoken. Prints LOAD OK, FIRST OK, LATER OK,
                        RESTORE OK, ADDONS OK (last)
.pkgmeta, .github/      packaging (gw2-ui, spoken-english) and the workflows
```

- Global `LittleTurtleGW2`, saved variables `LittleTurtleGW2DB`, commands `/ltg` and
  `/littleturtlegw2`, frames `LittleTurtleGW2Intro*`: nothing shares a name with LittleTurtle.
- No libraries.

## Rules

- **Nothing is applied automatically for now** (the owner, 2026-12-14: "i don't want to auto
  apply settings right now"). The setup feature is off by default (`defaultEnabled = false` in
  `Modules/Addons.lua`); the player switches it on in the options or with `/ltg addons`. While
  it is off nothing of GW2 UI's or Spoken's is read or written. Do not turn it on by default
  without the owner's say-so.
- LittleTurtle's other rules hold here except "Blizzard-native look" and "No theming": always
  reversible, once on the first run takes over and updates follow by themselves, player-facing
  text short and plain, no duplication, no release without the owner's say-so.
- **Never copy code or art from GW2 UI or Spoken.** GW2 UI's repository has no licence file
  (all rights reserved by default). Depend on them and set their settings.

## What was read in GW2 UI (github.com/Mortalknight/GW2_UI, commit of 2026-12-03)

- Supports Forever: interface 16001, game type `camelot`, `Games/Forever`.
- Global `GW2_ADDON` is its namespace. `.settings` is the profile in use (AceDB
  `GW2UI_DATABASE`, one "Default" profile unless the player makes more), `.private` the
  character's own (`GW2UI_PRIVATE_DB`), `.GetVersionString()` the installed version.
- The welcome: in its PLAYER_LOGIN handler (`Core/GW2_ui.lua`), `private.GW2_UI_VERSION ==
  "WELCOME"` opens the setup window, another version than the installed one opens the settings
  window on the changelog, then the installed version is written. Its handler runs before this
  addon's, so the welcome is marked at this addon's ADDON_LOADED (`MarkWelcome`) and written
  down at PLAYER_LOGIN.
- `settings.immersiveQuesting.spokenSync` (default true): the quest window follows Spoken
  (`Games/Shared/Immersive/Questing/SpokenSync.lua`).
- Profiles: `GW2_ADDON.AddProfile(name, false, profileTable)` stores a profile table
  (`Settings/settingsWindowProfilesTab.lua`); `GW2_ADDON.globalSettings:SetProfile(name)` is
  AceDB's switch. Not used yet.
- Its setup window's one-click install (`Settings/welcome.lua`, `ApplyExpressInstall`) sets up
  chat, game settings, pixel perfection, fonts and a playstyle. Skipping the welcome skips that
  too, until a bundled profile does the same.
- Spoken: what LittleTurtle's `docs/notes/spoken.md` says.

## Open

1. A bundled GW2 UI profile: the owner sets GW2 UI up in game and exports it (Profiles tab). A
   feature of its own then makes a "LittleTurtle" profile and switches to it, as LittleTurtle
   does for Questie and Baganator.
2. Where Spoken's subtitles sit against GW2 UI's cast bar and party frames: a `Subtitle` line
   in `Modules/AddonsData.lua` once picked in game.
3. Whether skipping GW2 UI's welcome is right before item 1 is done (its one-click install is
   skipped with it).
4. In game: `/dump GW2_ADDON.private.GW2_UI_VERSION`, and that no welcome window opens on a
   new character.
5. CurseForge: project 1873820, created by the owner on 2026-12-14 and shown as "Unlisted"
   ("i want it to not show up to people other than me or with the link right now"). Its ID
   is in the `.toc`. Left: the repo secret `CF_API_KEY` (the owner's, for tagged releases to
   upload), listing it publicly when the owner says so, and a logo of its own (the turtle's
   is used for now). The page text is pasted by hand from `docs/`.
6. Game settings, keybindings, map marks and the other addons of LittleTurtle: none are here.

## How to work here

```
pip install lupa
python3 tests/harness.py .
```

- Five lines must print; `ADDONS OK` stays the last.
- A release is a `v*` tag, on the owner's say-so only.
- No pull requests (the owner, 2026-12-14: "don't worry about pr's and all that shit, just do
  branches and merges"). Work on a branch, run the harness, merge it into `main` and push.
