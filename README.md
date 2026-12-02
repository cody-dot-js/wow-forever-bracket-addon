# Bracket

A World of Warcraft add-on for the **WoW Forever** client. It shows the level range of a zone on the world map, and the places in that zone that are much higher or lower.

```
Tirisfal Glades 5-12, Ruins of Lordaeron 15-22, Scarlet Monastery 30-46
```

## What it does

- **Continent map.** Hover a zone. The level range and the outliers show below the game's name of that zone.
- **Zone map.** The bottom of the map shows the zone, its level range, and its outliers. A long line breaks after a comma, so it stays clear of the corners of the map.
- **Area in a zone.** On a zone map, hover a discovered area. Its level shows below the game's name of that area. For an area that you did not discover, the tooltip of [Uncharted](https://github.com/cody-dot-js/wow-forever-uncharted-addon) shows the level, if you have that add-on.
- **Outliers.** A dungeon, a raid, or an area with levels that are all above or all below the range of the zone, such as Scarlet Monastery (30-46) in Tirisfal Glades (5-12), or Alcaz Island (61) in Dustwallow Marsh (36-43).
- **Cities.** A city has no range. Its line shows its dungeon, such as Stormwind Stockade (24-32).
- **Colour.** Each range has the colour of its difficulty for your level: red, orange, yellow, green, or grey, with the steps of the quest colours.

There are no options and no commands.

## Install

The add-on folder must have the name `Bracket`.

### With the script (macOS, Linux)

```sh
curl -fsSL https://raw.githubusercontent.com/cody-dot-js/wow-forever-bracket-addon/main/install.sh | sh
```

If the game is not in `/Applications/World of Warcraft`, clone the repository and give the path:

```sh
./install.sh "/path/to/World of Warcraft"
```

Run the script again to update.

### With git

macOS:

```sh
git clone https://github.com/cody-dot-js/wow-forever-bracket-addon.git \
  "/Applications/World of Warcraft/_forever_/Interface/AddOns/Bracket"
```

Windows (PowerShell):

```powershell
git clone https://github.com/cody-dot-js/wow-forever-bracket-addon.git `
  "C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\Bracket"
```

To update, run `git pull` in that folder.

### By hand

1. On GitHub, select **Code**, then **Download ZIP**.
2. Extract the ZIP.
3. Rename the folder from `wow-forever-bracket-addon-main` to `Bracket`.
4. Move it into `World of Warcraft/_forever_/Interface/AddOns/`.

### Then

1. Start the game again. A `/reload` does not find a new add-on.
2. In the add-on list, enable **Bracket**.
3. Open the world map.

Coding agents: see [AGENTS.md](AGENTS.md).

## Where the levels come from

`tools/build_data.py` reads the levels from the client tables. No level is typed by hand.

- **A level for each sub-area** (`AreaTable.ExplorationLevel`). The range of a zone is the lowest to the highest level of its sub-areas. Only a sub-area with map art counts: the table also has places that are not in the game.
- **The Group Finder ranges** (`GroupFinderActivity`). Each dungeon and raid has a level range. A dungeon with more than one entry, such as the wings of Scarlet Monastery, gets one range for all of them. Each zone has a range too, but it is wide (Tirisfal Glades is 1-14), so it is used only for a zone with no sub-area levels: Mount Hyjal (55-60).

A sub-area is an outlier if it is at one end of the zone, 5 or more levels from the next sub-area, and with not more than a quarter of the sub-areas. It is then not part of the range. Deadwind Pass has two low and two high sub-areas, so its range is 50-60 with no outlier.

A dungeon or a raid is an outlier if its full range is above or below the range of its zone.

The zone of a dungeon comes from the client tables: a sub-area of a zone with the name of the dungeon, or the position of its entrance on the continent. For a position, the add-on asks the game which zone is there (`C_Map.GetMapInfoAtPosition`), one time.

## Limits

- **An area has one level, not a range.** The client tables have one level for each sub-area. Some sub-areas, such as Deathknell, have none: they show no level.
- **Shen'dralas has no line.** The client tables have no levels for it.
- **Some dungeons and raids are not shown.** The client tables have no entrance for City of Dalaran, The Drowned City, The Hall of Thanes, Karazhan Crypts, Naxxramas, Nightmare Grove, Scarlet Enclave, and Storm Cliffs. `tools/build_data.py` prints this list.
- **English names for outliers.** The zone name comes from the client. The names of dungeons and sub-areas come from the data.
- **Client.** The data is for build 1.60.1.71139. After a patch, build the data again.

## Files

| File | Purpose |
| --- | --- |
| `Bracket.toc` | The add-on manifest. |
| `Core.lua` | The pure core: the colours, the outlier rule for dungeons, the text of the line. It does not touch the game API. |
| `Bracket.lua` | The edges: reads the map and the cursor, owns the two lines of text, and sets the global `Bracket` for other add-ons. |
| `Data.lua` | Generated. The range and the outlier sub-areas of each zone, the level of each sub-area, and each dungeon and raid. |
| `tools/build_data.py` | Builds `Data.lua`. |
| `tools/package.sh` | Builds and validates the release zip. |
| `tests/` | The tests. Not part of the release zip. |

The cost at run time is small. The frame is a child of the map, so the add-on does no work while the map is closed, and it registers no event after login. While the map is open, a frame does no work if the map and the cursor are the same as in the last frame. After the cursor moves, the add-on makes one call to the game: for the sub-area on a zone map, for the zone on a continent map. The text changes only when the zone or the level of the sub-area changes.

## For other add-ons

`Bracket.AreaText(ids)` takes a list of `AreaTable` IDs of sub-areas. It returns their level or level range as text, with the colour for the level of the player, or `nil` if no ID has a level.

## Tests

```sh
luajit tests/run.lua
```

This needs [LuaJIT](https://luajit.org/) or Lua 5.1. There are three test files:

| File | What it proves |
| --- | --- |
| `tests/core_test.lua` | The pure functions give correct results, with each step of the colours and of the outlier rule. |
| `tests/data_test.lua` | `Data.lua` has a valid shape, and known values are correct: Tirisfal Glades is 5-12, Scarlet Monastery is 30-46, Mount Hyjal is 55-60. |
| `tests/addon_test.lua` | The full add-on runs with the real data on a fake game API (`tests/fake_game.lua`). It checks the lines that a player sees on zone, city, and continent maps, and the level of the sub-area at the cursor. |

The fake game API uses strict globals: a read or a write of an undefined global is an error. An unknown frame method is an error too.

The tests cannot prove that the real game draws the lines, that the hover line is below the game's zone name, that the game reports the sub-area at the cursor, or that the game puts each dungeon in the correct zone. A check in the game is still necessary.

CI runs the tests and builds the release zip for each push.

## Build the data again

```sh
python3 tools/build_data.py
luajit tests/run.lua
```

The tool needs only the Python standard library. It downloads the client tables from [wago.tools](https://wago.tools) into `tools/.cache/`. To use a different client build, give `--build`.

## Release

```sh
tools/package.sh
```

This writes `dist/Bracket-<version>.zip` from the last commit. The zip has one folder, `Bracket`, with only the files the game needs. The script fails if the zip has an unexpected file, or if a file from `Bracket.toc` is missing.

To publish a release, set `## Version:` in `Bracket.toc`, commit, and push a tag `v<version>`. The release workflow runs the tests, builds the zip, and attaches it to a GitHub release.

## Design rules

- **Pure core, effects at the edges.** Logic is in `Core.lua` as functions of their arguments. `Bracket.lua` calls them.
- **Do the work in the build.** The ranges and the sub-area outliers are in `Data.lua`. The add-on does not compute them.
- **Derive, do not sync.** The add-on asks the game which zone holds a dungeon entrance. It keeps no copy of the player level.
- **Keep the hot path lean.** No work while the map is closed. No text change while the zone stays the same.
- **Validate at the boundary.** A result from the game with a wrong shape gives no line and no error. The tests validate the data.
- **Write less code.** No libraries, no options, no saved variables, no slash command.
- **Prove it works.** Tests check what a player sees, and each test can fail.

## Legal

The code has the MIT license. World of Warcraft and its data are the property of Blizzard Entertainment. This add-on is not affiliated with Blizzard Entertainment.
