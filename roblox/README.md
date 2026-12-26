# Horde Street for Roblox

`HordeStreet.rbxl` is the finished place. Open it in Roblox Studio (File > Open from File) and press Play.

- `src/shared/Data.luau`: every number to tune (levels, weapons, items, zombies, prices).
- `src/shared/Models.luau`: every model, built from Roblox parts. `Street.luau` builds the street.
- `src/server/Sim.luau`: the rules of a run. `Main.server.luau`: players, saving, messages.
- `src/client/Main.client.luau`: drawing, camera, sound. `Hud.luau`: menus and bars.

You can edit scripts in Studio directly. To rebuild the place from these files instead, run `./build.sh` (needs `rojo` and `lune`); it overwrites `HordeStreet.rbxl`, so anything changed only in Studio is lost.

Checks, run from this folder: `lune run test/server 1` (also 2, 3, 4), `lune run test/bot 1 10`, `lune run test/play OUTDIR 6 40 1100 620 keys`. They use a pretend Roblox, so they do not replace a test in Studio.

Saving needs a published place. To test it in Studio, turn on "Enable Studio Access to API Services" in Game Settings > Security.
