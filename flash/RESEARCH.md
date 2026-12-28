# Randomness in the Flash game, and how the seeds work

Everything here describes the game in our own words; the repository has no game code. Line numbers would only make sense
with a decompiled copy, so places are named by their number in [`data/sites.json`](data/sites.json): the n-th random number
in the bytecode of the game clip (sprite 6765), starting at 0.

## 1. What the game has

ActionScript 2 has two sources of random numbers, and the game uses both:

| | Bytecode | In the game |
|---|---|---|
| `random(n)` | an instruction of its own, `ActionRandomNumber` (0x30) | 837 places |
| `Math.random()` | a method call (0x52) on `Math` | 100 places |

`random(n)` really is an instruction. There is no function a script could replace, neither on `_global` nor in the game
clip, and the player has no way to seed it. So a mod that only adds a script can't have seeds: the bytecode has to change.
`Math.random` could be replaced, but then all 100 places would share one sequence, and the visual ones would use it up.

922 of the 937 are in the game clip. The other 15 are in the menu, in effects and in the list of sounds.

### What they decide

341 of the 922 decide what a run looks like:

| Group | Places | |
|---|---|---|
| floors | 100 | layout, size, curses, bosses, special rooms, which of the rooms are used, devil and angel rooms, teleports |
| items | 64 | the pools filled at the start of a run, drawing from them, skipping items, what a shop sells |
| drops | 151 | room rewards, pickup kinds, chests, champions, minibosses, poops, machines, beggars, pills, cards, trinkets |
| enemies | 21 | variants, champions, eternal enemies, challenge waves |
| run | 5 | pill colours, boss rush floors |

The other 581 are fights, particles, sounds and animation. They stay as they are.

### Why one seeded sequence isn't enough

With one sequence for everything, a fly turning left would change the next treasure room. The number of random numbers used
up in a second depends on the enemies, the tears and the frame rate. Even without those, the game has shared state that
depends on the order of the rooms:

- **Item pools** are shared by all rooms. Every item drawn is taken out, so each later draw is from another pool.
- **The balance of stat items**: the more items that raise the stats Isaac has, the more often the game skips them.
- **Trinkets** come out of one list.
- **Pill colours** get their effect when the first pill of a colour is taken, and an effect that is taken is skipped.
- **Eternal enemies** (hard mode) are counted up over the rooms.
- **The generator looks at the player**: full health, coins and a devil room visited before change which special rooms
  a floor has.
- **Unlocks** change pools, bosses, curses and chests.

## 2. The solution

### Bytecode

The payload lists the numbers of the 341 places. On the player's PC the patcher replaces each instruction with a call:

    random(n)      ->  tfmRandom(place, n)
    Math.random()  ->  tfmMathRandom(place)

That makes the script longer, so all jumps and function lengths after it are calculated again (`patch_random` in
`patcher/seeds_patcher.py`). The patcher refuses a game whose script has another number of random numbers, a jump that
doesn't lead to an instruction, and a function that would get longer than the format allows (the biggest one has 42 of
64 KB). The payload has only numbers and our own code.

### Streams

Every place has a *kind* that says which stream its numbers come from. A stream is a hash of the seed, the character and
what it belongs to:

| Kind | Belongs to |
|---|---|
| `run`, `pools` | the run |
| `floor`, `door`, `keep` | the floor |
| `load`, `eternal` | the room, while it is being built |
| `pickup`, `trinket`, `event` | the event that made it (a chest, a room reward, ...), else the room |
| `reward`, `chest`, `champion`, `miniboss`, `tile` | begin an event with its own key |
| `room` | the room: the n-th use of a machine there |
| `item`, `accept` | the item plan |
| `pill` | the pill colour |

Within a stream every place has its own sequence, so a number that is only drawn under some condition doesn't move the
others. Hash: the finalizer of MurmurHash3, with the multiplication split in halves because Flash calculates with doubles.
Sequence: a Lehmer generator (x * 48271 mod 2^31 - 1).

### Items

When a run starts, every place that can have an item gets one (`as2/seeds_plan.as`): two for each treasure room, one for a
boss, three for a shop and so on, on every floor, none twice. The balance of stat items is applied to the plan. The game
still draws an index from its pool, but the mod answers with the index of the planned item. Rerolls, chests and beggars get
items that aren't planned anywhere. An item Isaac already has is replaced.

### Unlocks

The plan is made as if everything was unlocked. Where it has an item that isn't, only that place gets another one. Three
characters next to the seed say which unlocks were used. One bit of the seed means *everything unlocked*; then a copy of
the unlocks is used while a floor is generated. The save is never written.

### The generator

While it chooses the special rooms, health, coins and earlier devil rooms are drawn from the seed, and put back right
after. So the map doesn't depend on how well the last floor went. In normal play such rooms are as common as for a player
who does fairly well.

### The seed

8 characters of Rebirth's alphabet are 40 bits: 32 of seed, 1 for everything unlocked, 7 to notice typing errors. `O`, `I`,
`U` and `5` aren't in the alphabet and are read as `0`, `1`, `V` and `S`. The daily seed is a hash of the date in UTC.

## 3. What still depends on the player

- Items Isaac owns, luck, and items that change floors or drops.
- An angel room instead of a devil room needs a devil room that was left alone, as in the original game.
- The effect of a pill the game doesn't allow at that moment (health up at full health) becomes another one.
- Unlocking something counts from the next run.

## 4. Tested

`tools/test/run.ps1` plays a seed in the real game three times, with the rooms in ascending, descending and random order,
and once each with another seed and another character. `compare.py` compares the plan of the items, the map, bosses,
curses, enemies, pedestals, shops and what is left in each room after the fight.

Results for 0.1.0, the same seed in the three orders:

| Floors | Character | Facts that are the same |
|---|---|---|
| 1 - 3 | Isaac | 73 of 73 and 73 of 73 |
| 4 - 5 | Isaac | 77 of 77 and 78 of 78 |
| 7 - 8 | Isaac | 88 of 88 and 88 of 88 |
| 1 - 3 | Eve, hard mode, everything unlocked | 82 of 83 and 83 of 83 |

The one difference: Isaac touched the drop of a miniboss and picked it up before the test looked. The numbers drawn for it
were the same (the `CALLS` lines of the log have every number drawn after a room was built). Another seed or another
character shares 0 - 2 of 73 facts, by chance.

The test measures what happens in the game, so it can be wrong about the mod: rooms the player walks into through an open
door and rewards of enemies that die slowly looked like differences until the test knew about them. Floor 6 was only
compared in part (40 of 40 and 38 of 38), it has the same generator as the others.
