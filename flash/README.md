# Seeds for The Binding of Isaac (Flash)

Seeded runs in the original Flash game ([Steam app 113200](https://store.steampowered.com/app/113200/The_Binding_of_Isaac/),
including Wrath of the Lamb and the Eternal Edition). Built like
[EID Flash](https://github.com/tomandesMSH/FlashTBoI-EID/blob/master/flash/README.md): the patcher works on the player's own
copy of the game, so no game files are ever distributed.

## How it works

The other mods only add a script to the game. This one also changes the game's bytecode, because `random(n)` is an
instruction in ActionScript 2 and can't be replaced from a script. [RESEARCH.md](RESEARCH.md) has the survey of the game's
random numbers and the design.

- **Release side** (`tools/make_payload.py`): compiles `as2/seeds_*.as` into a DoAction tag and turns
  `data/sites.json` into tables for the script and into the list of `patches`.
- **Player side** (`patcher/seeds_patcher.py`, Python standard library only): replaces the listed random numbers with calls,
  inserts the script into frame 1, writes `Seeds/isaac_seeds.swf` and `Seeds/Seeds.exe`.

### `patches` in the payload

    "patches": [{"type": "random", "sprite": 6765, "count": 922,
                 "function": "tfmRandom", "math_function": "tfmMathRandom", "calls": [[index, place], ...]}]

`index` counts every `random(n)` and `Math.random()` in the scripts of the sprite, `count` is how many there must be. TBoI
Flash Mods applies the same format (`flashmods/swf.py`). Payloads without the key work as before.

### For other mods

`_root.tfmSeed` = `{code, chosen, daily, all, unlocks, character}`: the seed of the run, whether the player chose it, the
date of the daily run or `""`, and the unlock characters or `""`. Run History saves it.

The script uses names that start with `sd` and `tfm`, the depth 1048506 and the SharedObject `tfm_seeds` (the last seed and
the setting; never the game's save). `as2/seeds_host.as` is the projector compatibility and achievement code all Flash mods
share.

## Layout

| Path | Purpose |
|---|---|
| `RESEARCH.md` | The game's random numbers, why they need bytecode changes, the design, what stays random. |
| `data/sites.json` | Every random number that matters: number, kind, group, what it decides. |
| `as2/seeds_host.as` | Projector compatibility (fullscreen, quit), same as in the other mods. |
| `as2/seeds_rng.as` | Seeds, streams, and the two functions the game calls. |
| `as2/seeds_plan.as` | Items, trinkets and pills. |
| `as2/seeds_ui.as` | The panel in the menu and the seed during a run. |
| `as2/seeds_debug.as` | Scripted test, only in `--debug` builds. |
| `launcher/SeedsLauncher.cs` | `Seeds.exe`: starts the projector, sends Steam achievements. |
| `patcher/` | The player-facing patcher, the generated payload and the instructions in the release zip. |
| `tools/build.py`, `make_payload.py` | Compile the script and the launcher into the payload, and apply it. |
| `tools/package.py`, `build_exe.py` | Release zip and `Seeds_Patcher.exe`. |
| `tools/swfdump.py` | Dumps `<work>/isaac.swf` with the patcher's code. |
| `tools/test/` | `test_patch.py` (bytecode, without the game), `run.ps1` and `compare.py` (scripted test in the game). |

Changing a number, kind or key in `sites.json`, the hash or the plan changes what existing seeds give. Don't, without a new
minor version and a note in the release.

## Building

Everything derived from the game lives in a work directory outside the repository: `$SEEDS_WORK`, else `$EID_FLASH_WORK`,
default `~/flash-isaac-decomp`. **Never commit those files.** Requirements: Windows, Python 3, a Java 21 runtime and JPEXS
FFDec in `<work>/tools` (or `$JAVA` / `$FFDEC_JAR`), and Adobe's Flash Player 32 projector.

```sh
python flash/tools/swfdump.py            # once: writes <work>/isaac.swf
python flash/tools/build.py              # refreshes the payload -> <work>/build/seeds/isaac_seeds.swf
python flash/tools/build.py --debug      # -> isaac_seeds_debug.swf (scripted test, 120 fps)
python flash/tools/package.py            # -> Seeds_<version>.zip
python flash/tools/build_exe.py          # -> exe/Seeds_Patcher.exe (pip install pyinstaller)
python flash/tools/test/test_patch.py    # tests of the bytecode changes, without the game
powershell -File flash/tools/test/run.ps1               # two floors, about two minutes
powershell -Command "& flash/tools/test/run.ps1 -Ranges 34,56,78 -Parts 0,1,2"   # later floors, one seed in three orders
powershell -Command "& flash/tools/test/run.ps1 -Parts 7,8,9"                    # Eve in hard mode
```

Release: bump `VERSION`, run `build.py`, `package.py` and `build_exe.py`, commit the refreshed payload, then attach the exe
and the zip to a release tagged `v<VERSION>`.
