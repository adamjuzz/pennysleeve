# Horde Street for Roblox

`HordeStreet.rbxl` is the finished place. Open it in Roblox Studio (File > Open from File) and press Play. `PUBLISH.md` says step by step how to put it online.

- `src/shared/Data.luau`: every number to tune (levels, weapons, items, zombies, prices).
- `src/shared/Mesh/`: the smooth models, made from the web game's models by `node tools/export-models.js`. `Meshes.luau` rebuilds them in the game.
- `src/shared/Models.luau`: simple part versions, used if Roblox does not allow the smooth ones. `Street.luau` builds the street.
- `src/shared/Progress.luau`: what players keep: rank, gear and merging, talents, crates and their odds, stars, patrol, daily jobs.
- `src/shared/Talents.luau`: the talent path (30 steps, ten choices of two) and what old saves turn into. What a choice does in a run: `p.perk` in `Sim.luau`. `src/client/Path.luau` draws the page.
- Weapon team-ups are `Data.TEAMS`; `p.team` in `Sim.luau` says which ones a player has.
- The daily challenge is `Data.daily` (level -1). Hats are `Data.HATS`; the player attribute `Hat` says who wears what.
- Buddies are `Data.BUDDIES` and `HELP` in `Sim.luau`. Street favours are `Data.FAVOURS` and `FAV`.
- Special moves are `Data.MOVES` and `SPECIAL` in `Sim.luau`. The album is `Data.ALBUM` with `Progress.STAMPS`.
- All night, the endless mode, is `Data.LEVELS[0]`, `Data.TWISTS` and `Sim:night`. The world list is the ordered store `HordeStreet-night-v1`.
- `src/shared/Extra.luau`: reasons to come back. Encores (the 60 levels again, tougher, after level 60), the weekly event, mastery goals and titles. `src/client/Pages.luau` shows them. The save keeps them in `enc`, `week`, `event`, `eventGot`, `weeks`, `evoWins`, `elites`, `mastery`, `titles` and `title`.
- `src/shared/Store.luau`: what is sold for Robux. Paste the ids from the Creator Dashboard here.
- `src/server/Sim.luau`: the rules of a run. `Main.server.luau`: players, saving, messages.
- Every player or team has a game of their own ("rooms" in `Main.server.luau`); up to `Data.TEAM` people in one.
- `src/shared/Corner.luau`: "Your corner", the place of your own between runs: what can stand there (`Corner.THINGS`; every boss in the album gets a statue by itself), the plant, "Nice!". `src/server/Corners.luau` knows who is in whose corner, `src/client/CornerView.luau` draws it, `CornerParts.luau` has the simple models. `lune run test/play OUTDIR 5 1 844 390 touch smooth corner` makes pictures of it.
- `src/server/Track.luau`: what is sent to Roblox Analytics. `Doctor.luau` and `src/client/Check.luau`: the checklist in Studio.
- `src/client/Main.client.luau`: drawing, camera, sound. `Hud.luau`: menus and bars.

You can edit scripts in Studio directly. To rebuild the place from these files instead, run `./build.sh` (needs `rojo` and `lune` 0.11.0); it overwrites `HordeStreet.rbxl`, so anything changed only in Studio is lost.

The smooth models work in Studio straight away. In a published game the owner must be ID verified and turn on "Allow Mesh / Image APIs" in Game Settings > Security. The Output window says whether they are on, and why not.

Checks, run from this folder: `lune run test/server 1` (also 2 to 28, 30, 40, 41, and `26s`), and `lune run test/guide` for the first run, `lune run test/bot 1 10` (levels, then number of players, then a number for different luck: compare several before judging a change in difficulty; `PICKS=1` or `PICKS=2` always takes the first or second talent of a choice; put `LAZY=still`, `LAZY=stand` or `LAZY=noups` in front to see how far somebody gets who does not move or does not take bags: they should lose; put `MAXED=1 ENCORE=5` in front to play an encore with the best gear), `lune run test/play OUTDIR 6 40 1100 620 keys`. They use a pretend Roblox, so they do not replace a test in Studio.

Saving needs a published place. To test it in Studio, turn on "Enable Studio Access to API Services" in Game Settings > Security.

## Music and sounds

- `audio/` holds four songs, two jingles and 35 sounds, all made for this game by `python3 tools/make-audio.py` (needs numpy and ffmpeg; `--check` measures the files).
- Roblox only plays uploaded files. Upload them and paste their ids in `src/shared/Audio.luau`, which says how. Until then the game plays small tunes on Roblox's own sounds.
- `src/client/Taps.luau` is the sound of every button and menu: hover, press, open, close, set, good and bad, one at a time. `good`, `set` and `bad` only follow an answer from the server (`Msg "ui"`). `lune run test/taps` checks it.
- `src/client/Music.luau` picks the song and fades between them. `lune run test/music` checks it.

## Languages

The code writes English. `src/shared/Words/init.luau` turns it into Spanish, Brazilian Portuguese, French, German or Indonesian on the way to the screen, picked from the language the player uses Roblox in. Each language is one file next to it, such as `Words/de.luau`: English on the left, the translation on the right, `{1}` for a number or a name that is filled in.

- After changing any text: `./build.sh`, then `lune run tools/words`. It lists what is missing in each language. `lune run tools/words de` prints the gaps of one language, ready to paste and fill in, and `lune run tools/words old` lists what is no longer used. A text without a translation is shown in English.
- `lune run test/words` checks all of it. `LOCALE=fr lune run test/words` looks for French texts that do not fit.
- `LOCALE=de lune run test/play ...` plays in another language.
- A label that shows a player's name needs the attribute `Raw` set to true, so the name is not translated.
- To turn off a language, take it out of `Words.LANGS`. The three words in Roblox's own player list (Level, Rank, Zombies) stay English.

## Models and animation

- **Zombies, monsters and bosses:** each is a file of its own, `tools/figs/NAME.py`, with a body, joints and things of its own. The kit is `tools/figure.py` (`tools/blender_people.py` holds the shapes under it). `python3 tools/figure.py NAME` makes it, `python3 tools/figure.py --look OUT.png NAME NAME` draws it from the front, the back, the side and small as in the game. A new one needs `make()`, an entry in `Data.FOES` and `Data.KINDS`, a `GAIT`, a simple version in `Models.luau`, and its name in the list in `Main.client.luau`.
- **Everything else with joints:** `tools/rigs.js` (birds, mower, robot, boombox, nail gun). After a change run `node tools/export-models.js`, `python3 tools/blender-models.py` and `./build.sh`.
- **Icon and store pictures:** `python3 tools/store_art.py icon horde bosses moving things friends` draws `store/` from the game's own models. `FAST=1` and `OUT=folder` make quick, rough ones. The letters are Fredoka One (free licence in `tools/font`).
- `python3 tools/blender-scene.py IN.json OUT.png` draws what `test/moves`, `test/gallery` or `test/play` wrote.
- `src/client/Animate.luau` holds every movement. `GAIT` at the top sets how each zombie walks.
- `lune run test/moves OUT.json walker:walk,foreman:charge 10 side` draws moves as strips of frames (10 columns; side, front or game).
- `lune run test/anim` watches every zombie, boss, weapon and buddy move: no broken numbers, sane joints, and feet that do not slide. With `speed` it also prints what 120 zombies cost.
- The newcomers of levels 11 to 57 (twelve zombies, three bosses) and the moves Big umbrella and Cheese wheel: rules in `Sim.luau` under "Late arrivals", effects and tips in `src/client/Zoo.luau`. `Data.DEBUTS` says at which level each zombie turns up, and `Data.nextNew(level)` finds what the Street page announces.
- Six monsters (mutt, gobbler, heap, angler, floaty, lamppost) first turn up at levels 11, 14, 24, 33, 37 and 44. Two bosses, `oak` and `slobber`, are only in All night and, from encore 2 on, at levels 30 and 50 (`Data.ENCORE_BOSS`).

## New since January 2027
- `src/first/`: loading screen and logo, shown before anything else is there.
- `src/server/Guard.luau`: checks how players move. `src/server/Badges.luau`: badges and their numbers.
- `test/all.sh`: every test at once. `test/live`: saving and buying as on a real server. `test/load`: how busy 12 games make the server. `test/menu`: menus on seven screen sizes.
- `lune run test/look OUTDIR 844x390,1920x1080 mid`, then `python3 tools/look.py OUTDIR`: pictures of every menu page, with warnings (`LOCALE=de` for a language).
- `tools/store_art.py`, `tools/shop_art.py`, `tools/trailer.py`: store pictures, shop and badge pictures, trailer.
- `src/shared/Season.luau`: the 28-day season, its 30 steps and what the season pass holds. `src/shared/Looks.luau`: trails, paints and pops. `src/client/SeasonView.luau` and `LooksView.luau` draw them. `lune run test/season 1` (to 10) checks them.
- `src/shared/Giant.luau` and `src/server/Giants.luau`: the giant boss for 1 to 6 players (what it pays; how it fights, with all its numbers at the top). `src/client/GiantView.luau` draws the plates. `lune run test/giant` plays it with teams of bots; `lune run test/giant 30 4 12` measures one team.
- `src/server/Friends.luau`: the friends list and joining a friend, `Crew.luau`: teams that change in the middle, `src/client/Together.luau`: their pages. `lune run test/together 1` (to 3) checks them.
- `src/shared/Moments.luau` (words and numbers), `src/server/Feel.luau` (counts) and `src/client/Feel.luau` (shows): rows, close calls, boss cards, the last seconds, results, the line that helps after a loss. `lune run test/feel`. `NEW=1 lune run test/bot 1 5` plays like somebody who has never seen the game.
- `src/client/Quality.luau`: lowers and raises by itself how much is drawn. `src/shared/MeshLite/`: simple bodies for zombies far away. `src/client/Comfort.luau`: the Settings panel (picture, shaking, buzzing, sound). `lune run test/phone 1` (to 8) checks them, `lune run test/crowd` counts what is drawn in a full street.
