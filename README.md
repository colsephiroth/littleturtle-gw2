# LittleTurtle Forever GW2

An addon rollup for World of Warcraft: Forever, built around
[GW2 UI](https://www.curseforge.com/wow/addons/gw2-ui). It is the owner's own set, and anyone
is welcome to use it. Install this one addon and the CurseForge app brings the others with it.
Folder and in-game name: `LittleTurtleGW2`.

It is a sister of [LittleTurtle Forever](https://github.com/colsephiroth/littleturtle), which
keeps the game's own look. The two are not meant to be installed together.

Right now the set is GW2 UI and Spoken: English. It will change.

- Nothing is set until you switch it on: Options > AddOns > LittleTurtle GW2 > "GW2 UI and
  Spoken setup", or `/ltg addons`. Until then GW2 UI and Spoken are exactly as they come.
- Switched on, it skips the welcome windows of GW2 UI and Spoken and sets a few of their
  settings, now and on each character's first login.
- Always reversible. What was there before is saved first, and the switch puts it back.
- While it is on, updates need no action. A new version is followed by itself at your next
  login. What you changed by hand stays as you have it.
- A help window (`/ltg help`) says what was set up.
- No code or art of GW2 UI or Spoken is in this addon. It depends on them and sets their settings.

## Requirements

- WoW: Forever (interface 16001)
- GW2 UI (required)
- Spoken: English (`SpokenAll`, required). It brings the English voice packs, about 3.1 GB.

## What is set, once switched on

| In | What | Set to |
| --- | --- | --- |
| GW2 UI | Its welcome and setup window | Marked as seen, per character |
| GW2 UI | "Follow Spoken Voice" (HUD > Immersive Questing) | On |
| Spoken | "Welcome to Spoken" | Marked as seen |
| Spoken | The chat line that invites to rate voices | Hidden |
| Spoken | "Read Quest Lines Once per Account" | On |
| Spoken | "Show Story Beside Map" | Off |
| Spoken | "Include Places Found Before" | Off |
| Spoken | "Stop When Book Closes" | On |
| Spoken | "Lock Position" | On |

- GW2 UI's changelog after one of its updates is left to GW2 UI.
- GW2 UI's setup window can still be opened from its settings (`/gw2 settings` > Setup).
- Not set yet: a GW2 UI profile, and where Spoken's subtitles sit.

## Commands

- `/ltg` opens the options (Options > AddOns > LittleTurtle GW2).
- `/ltg help` shows what was set up on this character.
- `/ltg addons` switches the setup on and sets everything, also over what you changed.
- `/ltg restore addons` puts back what was there before and switches the setup off.
- `/ltg defaults`, `/ltg reconcile`, `/ltg list`, `/ltg enable|disable|toggle <module>`,
  `/ltg debug`.

## Install by hand

Copy this folder to `World of Warcraft\_forever_\Interface\AddOns\LittleTurtleGW2`, and install
GW2 UI and Spoken: English yourself. Restart the game completely after adding files.

## Licence

MIT. GW2 UI and Spoken belong to their authors and are not included.
