Seeds for The Binding of Isaac (Flash)
=====================================

Adds seeds to the original Flash version of The Binding of Isaac (Steam, including Wrath of the
Lamb): the same seed with the same character is the same run. With a daily run.

This package contains NO game files. The patcher builds the modded game from your own copy.


Requirements
------------
- Windows
- The Binding of Isaac (Flash) installed, e.g. from Steam
- For the script version only: Python 3.8 or newer (https://www.python.org/downloads/),
  no extra packages needed


Install
-------
With the exe (Seeds_Patcher.exe):
1. Put Seeds_Patcher.exe in the folder where you want to keep the game (the "Seeds"
   folder is created next to it) and double-click it.
2. A game window appears for a few seconds while the patcher reads the game, then closes.
3. At the end, the patcher shows a Steam launch option and copies it to your clipboard
   (see "Steam" below).
4. Start the game with Steam's Play button (after pasting the launch option) or with
   "Seeds\Seeds.exe".

With the Python script (this zip):
1. Unzip this folder anywhere.
2. Open a command prompt in this folder and run:

       python seeds_patcher.py --get-projector

3. Start the game with Steam's Play button (after pasting the launch option it shows) or with
   "Seeds\Seeds.exe".

If the game is not in your Steam library, add --game "<folder with Isaac.exe>"
(for the exe: run it from a command prompt with that option).

The exe and --get-projector download Adobe's official Flash Player 32 projector
(flashplayer_32_sa.exe) from fpdownload.macromedia.com and check its fingerprint. You can also put
your own copy into the "Seeds" folder instead (exe: use --no-projector).


Together with other mods
------------------------
The easiest way is the TBoI Flash Mods installer:
https://github.com/tomandesMSH/FlashTBoI-Mods/releases/latest

With the patchers: install one mod, then the next one on its result (command prompt in the folder
that has both the other mod's folder and the patcher):

    Seeds_Patcher.exe --swf "Stats HUD\isaac_stats.swf"
    (or: python seeds_patcher.py --get-projector --swf "Stats HUD\isaac_stats.swf")

Install Run History after Seeds, and use its launch option: the other launchers don't save runs.


Steam
-----
At the end, the patcher shows a launch option like this and copies it to your clipboard:

    "<your folder>\Seeds\Seeds.exe" %command%

Paste it into Steam: Library > right-click The Binding of Isaac > Properties > General >
Launch Options. Steam's Play button then starts Seeds instead of the normal game, and Steam
still shows the game as running and counts your playtime.

- If you move the "Seeds" folder, run the patcher again and paste the new launch option.
- To play the normal game again, clear the Launch Options box.


Playing
-------
- F4 in the main menu opens the seed panel: type or paste a seed and press Enter, or choose random
  seeds, the daily run, or random seeds with everything unlocked. Then start a run as usual.
- F4 during a run copies its seed. The seed is shown when a run starts, on the pause screen and on
  the death screen.
- The same seed with the same character gives the same run. A seed you typed stays until you choose
  something else, also when you restart with R.
- Seeds depend on what you have unlocked. The three characters in brackets after the seed say with
  which unlocks it was played: when they are the same for two players, so is the run. Daily runs and
  "everything unlocked" seeds are the same for everybody. They don't unlock anything in your save.
- The modded game uses the same save as the Steam version: your unlocks and progress carry
  over in both directions. Don't run both versions at the same time, or one may overwrite the
  other's progress.
- Steam achievements: the launcher sends the achievements you unlock to Steam a few seconds
  later, with the game's own FlashAchievements.exe (Steam must be running). achievements.log
  next to the launcher shows what was sent.
- Your game files are never modified. To uninstall, clear the Steam launch option (if you set
  it) and delete the "Seeds" folder.


Credits
-------
The Binding of Isaac (c) Edmund McMillen & Florian Himsl.
