# Edelvale

A cozy MMO-lite Roblox game in a frozen, Skyrim-style northern valley (original art, no Skyrim IP).
Players start as a **Novice**, explore, pick edelweiss, discover places and forage, and become an
**Adept** at level 10. README.md describes the game; this file is how to work on it.

## Project

- Rojo 7.6.1 project (`default.project.json`), Luau with `--!strict` everywhere.
- `src/Shared` → ReplicatedStorage.Shared · `src/Server` → ServerScriptService.Edelvale ·
  `src/Client` → StarterPlayer.StarterPlayerScripts · `src/ReplicatedFirst` → ReplicatedFirst
- The valley is **generated at runtime** (Main.server.luau): Environment → terrain
  (TerrainBuilder + Shared/HeightField) → props (Props) → spawns → DayCycle → `WorldReady`.
  The edit-mode viewport is empty unless baked (`Bake.run()`).
- Tunables live in `Shared/WorldConfig.luau`; sky colours in `Server/Environment.luau`
  (`DAY`, `NIGHT`, `DUSK`); terrain colours in `TerrainBuilder` `PALETTE`.

## Commands

```bash
rojo build default.project.json -o Edelvale.rbxl   # build a place file
rojo serve                                         # live-sync src/ into Studio (Rojo plugin)
rojo sourcemap default.project.json -o sourcemap.json
luau-lsp analyze --sourcemap=sourcemap.json --base-luaurc=.luaurc src   # type-check
```

Tools are pinned in `rokit.toml` (`rokit install`). Type-check after every change; the code
should stay free of luau-lsp errors.

### Blender (creature models, README → Models)

- Headless Blender is PyPI `bpy` (Blender 5.0) in a Python 3.11 venv with numpy:
  `python3.11 -m venv .venv && .venv/bin/pip install bpy numpy`. Cycles on CPU only (EEVEE needs a GPU).
- `.venv/bin/python blender/build.py [horse] [dragon]` writes `models/<Name>.fbx` (skinned,
  embedded texture), `.png` (baked texture) and `.blend`. No args builds both.
- `.venv/bin/python blender/look.py <horse|dragon> [--clay] [--top] [--out DIR]` renders
  front/side/back stills to `models/renders`. Look at them after every model change and show Hunter.
- `horse.py` / `dragon.py` each define `build()`, `paint()`, `BONES`, `weigh()` and `POSE`.
  `sculpt.py`, `tack.py` and `build.py` are shared: a change there affects **both** creatures,
  so rebuild and look at both.
- Mind the budget. Each creature joins into one mesh (one MeshPart); build.py prints its
  triangle count. Roblox caps a mesh at 20,000 triangles and phones care well before that;
  density is set by `faces=` in `Blob.finish`. Keep creatures one mesh, not many parts.
- Authored in studs, +Z up, facing +Y; the FBX export settings convert to Roblox axes.
  Bone names (and the non-deforming `Saddle` rider marker) are what game code will use.
  Mount gameplay (summon, ride, flight) isn't built yet.
- **bpy gotcha:** adding a mesh attribute (`attributes.new`, `color_attributes.new`)
  invalidates existing Python references to that mesh's other attributes. Writing through a
  stale reference segfaulted Blender. Add all attributes first, then re-fetch each by name.

## Roblox Studio

- The working place is `~/Documents/Edelvale — Hoarfrost.rbxl`. Save with File → Save to File.
- Claude Code talks to Studio through Studio's built-in MCP server (execute_luau, multi_edit,
  script_read, screen_capture, start_stop_play, get_console_output, get_studio_state).
- Keep Studio and `src/` identical. Prefer `rojo serve`; otherwise apply the same edit to both
  (multi_edit in Studio) and spot-check that the Studio source matches the file.
- Before calling something done: playtest (start_stop_play), read get_console_output for
  errors, and screen_capture the result.

### Studio gotchas (learned the hard way)

- In edit mode, `require` caches modules. To run fresh code in edit mode, clone the module
  folders, rename the original (e.g. `Shared` → `Shared_original`), require the clones, then
  destroy the clones and restore the name.
- screen_capture only renders when the Studio main window is on screen (not minimized).
- `Lighting.Technology` can't be read or set from execute_luau (capability error).
- Never set `Model.PrimaryPart` on props placed with `PivotTo`: it overrides `WorldPivot` and
  things spawn buried.
- execute_luau needs `datamodel_type` (Edit, Server or Client).

## Conventions

- Client-only effects (snow, footprints, breath, particles, Retro look) are LocalScripts that
  build their own instances, so each player sees their own and the server does no work.
- CollectionService tags drive day/night: `NightLight` (lights on at night), `NightFX`
  (aurora beams, emitters), `NightGlow` (parts go Neon at night; day material saved in the
  `DayMaterial` attribute), `Flicker` (fire lights).
- Comments explain *why*, in plain sentences. Keep the cozy, quiet tone in player-facing text.
- Sounds are free Creator Store audio; asset IDs are documented in README → Sound.
- Watch the part count (about 26,000 now, mostly the snow-capped trees). It matters on phones.

## Decisions so far

- Frozen tundra re-theme, cone firs and pines with snow caps. Cube/Minecraft trees were
  tried and **rejected**; don't bring them back.
- Retro look (PS2/GameCube-style, after gsimone's breakdown) is the default; V or the Look
  button switches to Modern. A third "Classic" look was declined.
- Ranks are only Novice and Adept for now (more tiers declined for the moment).
- Ideas not yet built: blizzards with whiteout fog, remembering the Look choice between
  visits, merging tree parts for mobile, spindrift off the peaks, lake mist.

## Working with Hunter

- Short, direct answers with bullet points.
- Any visual change: show a picture, ideally a before/after comparison from the same camera.
- End each update with a short **Recap** of what changed, what was tested, and anything to watch.
