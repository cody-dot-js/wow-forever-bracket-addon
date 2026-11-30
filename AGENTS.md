# Agent guide

Bracket is a World of Warcraft add-on for the WoW Forever client (`_forever_`, interface 16001). [README.md](README.md) describes the features and the files.

## Install it for a user

1. Find the game folder. Defaults:
   - macOS: `/Applications/World of Warcraft`
   - Windows: `C:\Program Files (x86)\World of Warcraft`
   If it is not there, ask the user for the path. Do not search the full disk.
2. Make sure that `<game>/_forever_` exists. If it does not, stop and tell the user: this add-on is only for WoW Forever.
3. Look at `<game>/_forever_/Interface/AddOns/Bracket`.
   - It does not exist: `git clone --depth 1 https://github.com/cody-dot-js/wow-forever-bracket-addon.git "<game>/_forever_/Interface/AddOns/Bracket"`
   - It is a git clone of this repository: `git -C "<that folder>" pull --ff-only`
   - It is something else: stop and ask the user. Do not delete it.
4. Make sure that `<game>/_forever_/Interface/AddOns/Bracket/Bracket.toc` exists. The folder name must be `Bracket`.
5. Tell the user to start the game again and to enable **Bracket** in the add-on list. A `/reload` does not find a new add-on. You cannot do this step.

On macOS and Linux, `./install.sh ["<game>"]` does steps 2 to 4.

Do not change other add-ons, the `WTF` folder, or game files.

## Change the code

Read [README.md](README.md) first: **Where the levels come from**, **Files**, and **Design rules**.

- Put logic in `Core.lua` as a pure function, and add its cases to `tests/core_test.lua`. `Bracket.lua` only reads the game API and owns the two lines of text.
- A change that a player sees gets a check in `tests/addon_test.lua`, through the fake game API. If the add-on calls a new game API, add it to `tests/fake_game.lua`.
- `Data.lua` is generated. Do not edit it. Change `tools/build_data.py`, run it, and run the tests.
- Do not put a level or a zone of a dungeon in the code from memory. It comes from the client tables. If the tables do not have it, the tool prints the dungeon as left out.
- Run `luajit tests/run.lua` after each change. Each file must print `ok`.
- A new test must be able to fail: break the code, see the test fail, then restore the code.
- Keep the add-on idle while the map is closed: no registered event after login, and the frame stays a child of the map.
- A new add-on file goes in `Bracket.toc` and in the file list in `tools/package.sh`. A new file that is not for the game goes in `.gitattributes`.
- Run `tools/package.sh` after a commit that adds or removes a file.
- You cannot run the game. Tell the user which behaviour is not tested in the game.
- Do not copy code or data from other add-ons.
- Do not push a tag or publish a release unless the user tells you to.
