# Handoff: Horde Street (Roblox)

State on 2026-12-30, branch `claude/tender-einstein-gimdrb` (it continues `claude/zen-gates-t9sxil`). Everything is committed and pushed. No pull request is open.
Read this first, then `README.md` (where things are in the code) and `PUBLISH.md` (putting it online).

## 1. The goal

A 3D horde survival game on Roblox: clear a street full of zombies, pick upgrades from bags, get stronger between runs.
It should be good enough to publish, keep players coming back, earn some Robux, and be safe from lawsuits.

What is in it now: 60 levels, then encores of all 60, an endless night mode, a daily challenge, a weekly event, teams, gear,
talents, buddies, hats, an album, your own corner, a shop, six languages, 31 kinds of zombies and monsters, 14 bosses, and 212 models finished in Blender.

## 2. The rules

**From the owner**
- Code, don't talk. Short, plain messages without technical words.
- Everything must be original. No names, characters, looks or sounds from other games.
- Follow Roblox policy: no paid random items, always show the odds. Hats are earned, never sold. No trading between players.
- Do not claim something works in Studio or on a phone if only the test tools were used.

**For the repository**
- All work is in `roblox/`. Leave `game/` (the web version) and the card app in the rest of the repository alone.
- Push only to the branch above. No pull request unless the owner asks. Never commit `.claude/` or secrets.
- Send the owner the finished `HordeStreet.rbxl` after a change.

**For the code**
- The server decides everything; a client can only ask. Menu success sounds and prizes wait for the server's answer.
- Run `./build.sh` before any test: the tests read the built file. It overwrites `HordeStreet.rbxl`, so edits made only in Studio are lost.
- Every new text needs all five translations (`src/shared/Words/`). `lune run test/words` finds gaps.
- Difficulty numbers are in `Data.HARD` in `src/shared/Data.luau`. Compare several bot runs before judging a change.

## 3. What was done

| Asked for | What was done | Main files |
|---|---|---|
| Better models | All 201 remade in Blender, nine new streets, new animation | `tools/blender-*.py`, `src/shared/Mesh/`, `Animate.luau` |
| "Remake every model of zombies and monsters, and add new ones" | All 25 zombies and 12 bosses again, each with a body of its own instead of one dressed-up doll. Six new monsters and two new bosses with their own moves. The plain backup shapes match | `tools/figure.py`, `tools/figs/`, `Models.luau`, `Sim.luau`, `Zoo.luau`, `Animate.luau` |
| "Maxed out at the start" | The opening with borrowed strong weapons is gone | `src/server/Fun.luau` |
| "I can stand still and win" | Tyres are thrown at campers, the crowd grows faster, bosses are tougher | `src/server/Camp.luau`, `Data.HARD` |
| "Make it so you can't just afk and have to move around. Make it difficult" | Staying in one part of the street (8 s) brings a whole load of tyres on it, also at the lemonade stand. Lanterns and the van no longer protect from single tyres. Some zombies cut you off, new ones come from the front, and nearly all numbers are harder. Levels 1 to 5 ease it in | `src/server/Camp.luau`, `Sim:spot`, `Data.HARD` |
| Found while checking | The menu script did not start: more than 200 locals in `Hud.new`. Pages now sit in `do ... end`; the build checks it | `src/client/Hud.luau`, `tools/room.luau` |
| The TikTok about menu sounds | Hover, press, open, close, set, good and bad; one at a time; follows the Sound switch | `src/client/Taps.luau`, `test/taps.luau` |

**Last test results**
- All 47 test parts listed in section 6 pass with lune 0.11.0.
- Lazy players, 2 runs on each of the 60 levels, wins before and now: standing with upgrades 0 and 0, walking only to the bags 9 and 0, a few steps to and fro 71 and 0, round and round in a small circle 76 and 16 (12 of them on lemonade stand levels; that one never stops walking).
- Never upgrading was not played again after this change; before it, it won 0 of 45 runs on levels 11 to 25.
- A bot that moves, upgrades and steps out of the tyre circles wins all 60 levels. With three kinds of luck 43, 30 and 24 at the first try (the version before: 50, 39 and 41), at most 8 tries for one level.

## 4. What failed, and what fixed it

- **First zombie remake looked sad and googly.** Smoother was not enough; the faces needed smaller heads and angry brows.
- **Strong weapons in the first seconds.** Meant to be exciting, it felt broken. Do not bring it back.
- **Old difficulty.** The starting nail gun alone could win, because the zombies grew too slowly.
- **The spin gave its prize sound before the wheel stopped.** It now waits.
- **`export-models.js` rewrites every model without the Blender finish.** Run `tools/blender-models.py` afterwards. To redo a few:
  copy the finished ones aside, `git checkout HEAD -- src/shared/Mesh`, copy them back. Check:
  `grep -L "Finished in" src/shared/Mesh/*.luau` must print nothing.
- **Feet slide when legs get much longer.** Hips may be at most 1.25 times as high as before. Run `test/anim` after changing any body.
- **Thin stripes and thin plates get lost when triangles are cut.** Make a stripe a shape of its own, and a plate a hard shape. Helpers are in `tools/figs/_*.py`.
- **Smooth models can fall back to blocks.** They need the owner's ID check and "Allow Mesh / Image APIs". The owner says both are on;
  nobody has confirmed it in the published game.
- **The menu script stopped loading after merges.** Luau allows 200 locals in one function. Each branch fitted, together they did not.
  Versions of the place file from before this fix have no menus. `./build.sh` now stops when a script has fewer than 10 left.
- **Other lune versions give false failures.** Up to 0.10.4 part 21 fails, and 0.10.5 looks the wrong way with the camera. Use 0.11.0.
- **Old servers keep the old version after an update.** Shut them down every time.

## 5. Not checked yet

- Nothing from the latest file has been run in Studio, on a phone, or with real players. The tests use a pretend Roblox (`test/fake.luau`).
- The new zombies, monsters and bosses were seen in Blender pictures and pretend game scenes only. How fast a phone draws them is not known.
- The angler and Old Slobber pull the player towards them. How that feels with a slow connection must be tried in Roblox.
- How hard it feels for real people, above all on a phone, is not known. If it is too hard, start with `bite`, `grow` and `top` in `Data.HARD`.
- Nobody who speaks the languages has read the new texts.
- How the tyres look and sound, and how the menu sounds feel, has not been seen or heard in the game.
- Levels 1 to 3 may be too easy: the bot finished them with 86 to 88% health. Level 1 still sometimes needs a second try.

## 6. What's next

1. **Owner:** open `HordeStreet.rbxl` in Studio, publish it over the game, shut down the old servers.
2. **Owner:** play levels 1 to 5 on a phone. If zombies are plain round or blocky shapes, send a screenshot and the Output window.
3. **Owner:** try it with two players, and check that coins and level are saved.
4. **Owner:** upload the files in `audio/` and paste their numbers into `Audio`. All ids are still 0, so built-in sounds play. Songs first.
5. **Owner:** make the nine shop items and paste their numbers into `Store`. Without a number they are hidden from players.
6. **Owner:** fill in the Roblox questionnaire, upload the icon and pictures from `store/` (see `PUBLISH.md`), then go public.
7. **Developer:** fix what the real play shows, then tune levels 1 to 3 in `Data.HARD`.
8. **Developer:** after a few days, look at Funnels in the Creator Dashboard and fix the biggest drop first.

### Tools and tests
Needs `rojo` (7.5.1) and `lune` (0.11.0, no other); models also need `node` and `pip install bpy`; sounds need `numpy` and `ffmpeg`.

```sh
cd roblox
./build.sh
lune run test/server 1     # also 2 to 28, 30, 40, 41 and 26s; 8 also as "8 no" and "8 fail"; 11 as "11 1" to "11 6"
lune run test/smoke        # must say: errors 0
lune run test/guide        # the first run of a new player
lune run test/taps         # menu sounds. Also: music, words, anim, collect
lune run test/bot 1 10     # plays levels. LAZY=still, stand, bags, hop, round or noups in front: players who hardly do anything
```
These do not depend on each other, so run about three at once.
