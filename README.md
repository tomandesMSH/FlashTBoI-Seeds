# Seeds for The Binding of Isaac (Flash)

Adds seeds to the original Flash game
([The Binding of Isaac](https://store.steampowered.com/app/113200/The_Binding_of_Isaac/), including Wrath of the
Lamb/Eternal DLC). The same seed with the same character is the same run: floors, rooms, items, bosses, enemies, drops,
pills. In which order you visit the rooms, or how fast you are, makes no difference.

- **Your seed**: type or paste 8 characters, as in Rebirth (`N9AX FE3Z`)
- **Random seeds**: every run has one, so you can play any run again or send it to a friend
- **Daily run**: one seed a day for everybody (the date in UTC, no server)
- The seed is shown when a run starts, on the pause screen and on the death screen

![The seed panel in the main menu](screenshots/panel.png)

![A run with its seed at the bottom](screenshots/run.png)

## Installation
No game files are distributed. The patcher builds the modded game from your own copy:

1. Download `Seeds_Patcher.exe` from the [latest release](https://github.com/tomandesMSH/FlashTBoI-Seeds/releases/latest) and put it in the folder where you want to keep the game.
2. Double-click it. A game window appears for a few seconds while it reads your game, then the patcher creates a `Seeds`
   folder next to itself (and downloads Adobe's Flash Player 32 projector into it).
3. At the end it shows a launch option (and copies it to your clipboard). Paste it into Steam: right-click
   The Binding of Isaac > Properties > General > **Launch Options**. Steam's **Play** button then starts the game with
   Seeds. Or start the game with `Seeds\Seeds.exe`.

**With other mods:** use the [TBoI Flash Mods](https://github.com/tomandesMSH/FlashTBoI-Mods/releases/latest) installer:
tick the mods you want, and it installs the newest version of each.

Prefer not to run an exe? The zip has the plain Python script (`python seeds_patcher.py --get-projector`).

## Playing
| Key | |
|---|---|
| `F4` in the main menu | the seed panel: type a seed, random seeds, daily run, copy the last seed |
| `F4` during a run | copies the seed of the run |

Choose the seed first, then the character. A seed you typed (and the daily run) stays until you choose something else, so
restarting with `R` plays the same run again. With random seeds every restart is a new run.

### Unlocks
What you have unlocked changes what can appear, so two players may not get the same run from the same seed. The seed is
shown with three more characters for that, e.g. `N9AX FE3Z (ZJ8)`: the same three characters mean the same unlocks for
the seed, and so the same run. With different ones the items both players have unlocked mostly stay in their places; the
floors and bosses can differ.

Daily runs, and random seeds with *everything unlocked* turned on in the panel, play as if everything was unlocked. They
are the same for everybody and have no such characters. Nothing gets unlocked in your save by that.

### What isn't fixed
Fights: how enemies move and shoot, your tears, and everything you only see or hear. What you do still counts as well: an
item you already have is replaced by another one, and luck changes drops.
The details are in [`flash/RESEARCH.md`](flash/RESEARCH.md).

Details: [`flash/patcher/README.txt`](flash/patcher/README.txt). Development and technical notes:
[`flash/README.md`](flash/README.md).

## Other mods
- [EID Flash](https://github.com/tomandesMSH/FlashTBoI-EID): descriptions for items, trinkets, cards and pills
- [Stats HUD](https://github.com/tomandesMSH/FlashTBoI-StatsHUD): your current stats on the screen
- [Debug Console](https://github.com/tomandesMSH/FlashTBoI-DebugConsole): Repentance's debug console (giveitem, spawn, goto, ...)
- [Run History](https://github.com/tomandesMSH/FlashTBoI-RunHistory): records your runs, with their seeds
- [TBoI Flash Mods](https://github.com/tomandesMSH/FlashTBoI-Mods/releases/latest): installer for all of them

## Credits
See [CREDITS.md](CREDITS.md).
