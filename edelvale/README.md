# Edelvale

A cozy MMO-lite for Roblox set in a frozen northern valley. You arrive at the trailhead as a level 1 **Novice**, explore snowfields and pine forest, find edelweiss, discover named places and forage, and at **level 10 you become an Adept**.

## Play it

1. Open `Edelvale.rbxl` in Roblox Studio.
2. Press **Play**. The server grows the valley in a few seconds behind a loading screen, then drops you at the trailhead.

The editor viewport is empty until you press Play, because the terrain is generated at runtime. To see and edit the valley in the editor, bake it (below).

**Controls:** WASD to walk, hold Shift to run (Run button on mobile), E to pick, forage or sit, V to switch between the Retro and Modern look.

## Progression

| Source | XP |
| --- | --- |
| Edelweiss (24, once each) | 60 |
| Discovering a place (7 named places) | 80; the trailhead 25, Eagle's Perch summit 150 |
| Foraging chanterelles / gentians (regrow per player after 90 s) | 15 / 20 |

- Level 10 takes 2,430 XP. Finding every flower and place gets you to about level 9; a little foraging does the rest.
- Ranks: **Novice** (level 1), **Adept** (level 10). Adepts get a gold nameplate, a faint golden aura and a faster run, and the promotion is announced in chat.
- Everyone has a nameplate showing name, level and rank. The player list shows Level and Rank.
- Add more ranks in `ReplicatedStorage.Shared.Levels`; tune XP in `WorldConfig.Xp`.
- To test the rank-up quickly in Studio, set `WorldConfig.StudioXpMultiplier = 10` (it's ignored in live servers).

## What's in the valley

- Procedural frozen tundra: snowfields with patches of dry grass and scree, jagged crags with glacier ice above the snowline, a frozen lake with a few dark open leads, and an old stone road worn into the hills
- About 380 snow-laden firs and pines, a scattering of dead trees, frosted shrubs, boulders and trail cairns
- A lake cabin with a snowy roof and icicles, warm string lights under the eaves, a crackling fireplace and a chimney plume, a dock with a bench and lantern, and a campfire with drifting embers ringed by log seats
- A cold, hazy overcast by day. Dusk passes through a warm, rosy glow; then the haze and cloud clear, the snow turns deep blue, the stars come out and an aurora ripples over the northern peaks
- After dark the cabin windows glow and spill lamplight onto the snow, and lanterns light the old road all the way from the trailhead to the cabin
- Snow falls around you (it stops under a roof), and your boots leave footprints in fresh snow that fill back in after about 20 seconds. Everyone sees everyone's trail; there are no prints on the stone road, ice or grass
- Winter sounds: a low wind outdoors that drops to a murmur under a roof, crunching footsteps on snow, and fire crackle by the hearth and campfire
- Your breath clouds in the cold air (not indoors)
- Snow particles: a puff of powder kicked up with each step, faint wisps of snow blowing low across the ground on the gusts, and diamond dust (tiny ice crystals) glinting in the air, brightest at night
- 24 edelweiss, tracked per player and saved between visits. Find them all for a flower crown
- 56 forage spots and 7 named places to discover, including a summit viewpoint

## Retro look

Edelvale starts in a **Retro** look: an old-console screen after gsimone's PS2/GameCube breakdown. Press **V** (or the Look button, bottom left) to switch to **Modern** and back. It only changes your own screen.

- Distance blur softens the far valley; bloom and sun shafts are wider and softer
- A light blur on the 3D world gives the soft GameCube look; the HUD stays sharp
- A chunky 4x4 ordered-dither pattern, scanlines and a vignette sit over the world

Roblox has no custom screen shaders, so a few parts of the real stack can't be done here: rendering at a truly low resolution, real colour-depth reduction, and composite-cable colour bleed. Tune strength at the top of `StarterPlayerScripts.RetroLook`.

## Bake the valley into the place

To sculpt or paint the terrain by hand (including with custom terrain materials), stop playing and paste this into Studio's Command Bar:

```lua
require(game.ServerScriptService.Edelvale.Bake).run()
```

Save the place. The game now uses your baked terrain and props instead of generating them. To go back:

```lua
require(game.ServerScriptService.Edelvale.Bake).clear()
```

## Tuning

Everything lives in `ReplicatedStorage.Shared.WorldConfig`: seed, world size, water level, snowline, trail and lake placement, flower count, day length, walk and run speed. Change `Seed` for a different valley.

- Day and night sky colours, haze and cloud: `DAY` and `NIGHT` at the top of `ServerScriptService.Edelvale.Environment`
- Terrain colours: `PALETTE` in `TerrainBuilder`
- Snowfall, blowing snow, diamond dust and wind: top of `StarterPlayerScripts.Weather`
- Footprint size, colour, how long they last, and the powder puffs: top of `StarterPlayerScripts.Footprints`

## Sound

All sounds are free Creator Store audio:

- Wind: `SoundService.Ambience` (ProSoundEffects "Barstow Wind, Light, Blustery, Low Howl")
- Fire crackle: `FIRE_SOUND` in `ServerScriptService.Edelvale.Props` (DistrokidOfficial "Fireplace Crackle")
- Snow footsteps: `CRUNCHES` in `StarterPlayerScripts.Footprints`

`SoundService.Pick` is empty: paste any audio asset ID into its `SoundId` for a sound when you pick an edelweiss.

## Saving

Progress (XP, discoveries, edelweiss, foraging) uses DataStores. In Studio, turn on *Game Settings → Security → Enable Studio Access to API Services* (the place must be published). Without it the game still runs; it just won't remember picks between sessions.

## Working on the code

The source is a [Rojo](https://rojo.space) project:

```
src/Shared            WorldConfig, Levels (XP and ranks), Zones, HeightField, Scatter
src/Server            Main, Profiles (saving), Progression, Nameplates, Discovery,
                      Forage, Edelweiss, TerrainBuilder, Props, Environment (sky),
                      DayCycle, Bake
src/Client            Hud, Progress (XP bar and banners), Movement, Weather (snowfall
                      and wind), Footprints (prints and crunch), Breath, RetroLook, UI
src/ReplicatedFirst   Loading screen
```

`rojo build -o Edelvale.rbxl` rebuilds the place; `rojo serve` live-syncs into Studio.

## Models (Blender)

The mounts are modelled in code with Blender, run from a script, so they can be rebuilt and tweaked without opening Blender:

- **Horse**: a sturdy dun Fjord-style horse with a cropped two-tone mane, a red wool blanket, a leather saddle and a bridle. About 4.8 studs at the withers, so an R15 player sits at a natural height.
- **Dragon**: a frost dragon with slate-blue scales, ice crystals down the spine, swept ivory horns and broad wings, saddled just behind the wing roots. About 22 studs nose to tail and 27 across the wings.

Mounts aren't in the game yet: there's no summoning, riding or dragon flight. These are the models, rigged and ready for it.

**Setup** (once). Blender runs as the `bpy` module from PyPI (Blender 5.0), which needs Python 3.11. No GPU needed: bakes and renders use Cycles on the CPU.

```bash
python3.11 -m venv .venv
.venv/bin/pip install bpy numpy
```

**Build**

```bash
.venv/bin/python blender/build.py               # both creatures
.venv/bin/python blender/build.py horse         # or just one (horse, dragon)
```

For each creature it sculpts the body from metaballs, paints it by region (coat, mane, hoof, saddle and so on), unwraps it, bakes the paint plus soft ambient occlusion into a 1024 px texture, then adds bones and skin weights and exports. It prints the triangle and bone count when done. With a full Blender install instead: `blender --background --python blender/build.py -- horse`.

**Review**

```bash
.venv/bin/python blender/look.py horse                      # front, side and back stills in models/renders
.venv/bin/python blender/look.py dragon --top               # plus a view from above
.venv/bin/python blender/look.py horse --clay --out /tmp/x  # bare shape, no paint or rig
```

`look.py` builds the creature from source rather than reading the FBX, posed with the `POSE` at the bottom of `horse.py` / `dragon.py`. It re-bakes `models/<Name>.png` on the way.

**Import into Studio**

1. File → Import 3D, and pick `models/Horse.fbx` (or `Dragon.fbx`).
2. It arrives as a MeshPart with Bones inside (a skinned mesh), already textured. The models are authored in studs; if the size looks wrong, check the importer's scale/unit setting.
3. If the texture doesn't come through, upload `models/<Name>.png` and set it as the MeshPart's `TextureID` (or a SurfaceAppearance `ColorMap`).
4. The `Saddle` bone doesn't bend the mesh; it marks where the rider sits. Animate by setting `Bone.Transform` from a script, or with Roblox animations.

Both rigs share `Root`, `Body`, `Hips`, `Neck`, `Head`, `Saddle`, and `ArmUpper`/`ArmLower`/`LegUpper`/`LegLower` with an `R` or `L` suffix. The horse adds `Tail` and `TailTip`; the dragon adds `NeckUpper`, `Tail1`-`Tail4`, and `Wing`/`WingForearm`/`WingHand` on each side.

**Files**

```
blender/build.py      the pipeline: paint, unwrap, bake, rig, export (both creatures)
blender/sculpt.py     shared shape helpers: metaball Blob, tubes, patches, mirror, join
blender/tack.py       shared riding tack: blanket, saddle, girth, stirrups and their colours
blender/horse.py      the horse: shape, paint, bones, skin weights, review pose
blender/dragon.py     the dragon: the same, plus wings and a baked scale pattern
blender/look.py       review renders
models/<Name>.fbx     skinned mesh, bones and embedded texture, for Studio
models/<Name>.png     the baked texture on its own
models/<Name>.blend   the rigged model, to open and pose in Blender
models/renders/       review stills
```

Creatures are authored with +Z up, facing +Y, right side at +X; the FBX export turns that into Roblox's Y up, facing -Z.
