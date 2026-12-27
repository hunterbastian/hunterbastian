# Firn

A skiing game for Roblox, set on one mountain in the Alps. Three runs drop 1,400 m from a rocky summit to a village, and a gondola takes you back up.

*Firn* is the German word for old, settled snow.

## Play it

1. Build the place: `rojo build -o Firn.rbxl`
2. Open `Firn.rbxl` in Roblox Studio and press **Play**.

The mountain is generated when the server starts, so Studio's edit view looks empty until you press Play.

| Key | Action |
| --- | --- |
| A / D | Turn (spin, in the air) |
| W | Push off, then tuck |
| S | Brake |
| Space | Jump |
| 1 / 2 / 3 | Start Edelweiss (blue), Murmeltier (red) or Nordwand (black) |
| R | Back to the start |
| G | Ride the gondola, up from the village or down from the summit |
| F | Skis on or off |
| B | Your gear, when you are standing still |

**Turn this on first:** the far mountains, trees, low cloud and ski gear are meshes built while the game loads. In Studio, open **Experience Settings > Security** and enable **Allow Mesh / Image APIs**, or a published game falls back to a much plainer horizon and simple block gear.

Gamepad and touch steer with the thumbstick.

## Your gear

Players come in as their own Roblox avatar, and nothing about it is changed. Stop anywhere and press **B**, or the Gear button, to choose skis, poles, goggles, a helmet and a pack. Everything is open from the first visit and comes in Bronze, Silver and Gold. The tiers are looks only: every ski rides the same, so the leaderboards stay fair.

Gear is saved with the player, fits any body size, and works on both blocky (R6) and modern (R15) avatars. To add an item, add a line to `src/shared/GearCatalog.luau`.

## The gondola

Ski or walk into either station and use the prompt, or press G anywhere in the village or at the summit. The next cabin is never more than six seconds away. You step in, ride for just under a minute, and step out at the other end. On the way, A / D turn the view and W / S tilt it. R skips the ride.

Cabins can be shared. Cabin speed, spacing and station speed are under `Config.Lift`.

## Timing

A run counts when you cross its start and finish. Each missed gate adds 3 seconds.

## Where things are

| To change | Edit |
| --- | --- |
| Speed, turning, medals, run names, colours | `src/shared/Config.luau` |
| Where the pistes run | `src/shared/Pistes.luau`, or drag them (below) |
| Knolls, kickers, summit and village ground | `src/shared/Mountain.luau` |
| Peaks, ridges and valleys | `tools/sculpt.py` (below) |
| Crags, ledges and where snow lies | `src/shared/Landscape.luau` |
| Rock, snow and forest colours in the distance | `src/client/Backdrop.luau` |
| The sea of cloud | `src/client/CloudSea.luau` |
| How skiing feels | `src/shared/SkiPhysics.luau` |
| Where trees stand, how they look | `src/shared/Forest.luau`, `src/client/Trees.luau` |
| Gates, markers, arches | `src/server/Scenery.luau` |
| Frame budget and scenery levels | `src/client/FrameBudget.luau` |
| Village, stations, summit | `src/server/Village.luau` |
| The gondola's route and motion | `src/shared/LiftPath.luau` |
| Gear items, tiers and the starter set | `src/shared/GearCatalog.luau` |
| Gear shapes and painted patterns | `src/client/GearModels.luau`, `src/client/GearArt.luau` |
| How gear sits on the body | `src/client/SkierGear.luau`, `src/shared/Body.luau` |
| Body poses | `src/client/SkierPose.luau` |
| Interface | `src/client/Hud.luau`, `src/client/LockerScreen.luau` |
| Light, haze, sky clouds, streaming | `default.project.json` |

For live editing, run `rojo serve` and connect with the Rojo plugin in Studio.

### Dragging the pistes

Each piste is a spline. In Studio's command bar, in edit mode:

```lua
require(game.ServerScriptService.Server.SplineTool).edit()
```

Drag the balls, then run the same line with `.apply()` to rebuild the snow round the new lines and save them. `.done()` clears up. If you use Rojo, copy the text of `Shared.Pistes` back into `src/shared/Pistes.luau`.

### Sculpting the range

`tools/sculpt.py` draws the ridges and valleys, wears them down with rivers, ice and rockfall, works out the shadows, and saves the result to `src/shared/Relief`. Change the `RIDGES` or `VALLEYS` lists, then:

```sh
pip install numpy scipy numba
lune run tools/pistes pistes.json
python3 tools/sculpt.py pistes.json
```

Shadows are baked for the sun in `default.project.json`. If you change `ClockTime` or `GeographicLatitude` there, change them in `sculpt.py` and run it again.

### Sculpting by hand

To edit the mountain in Studio instead of generating it, run this once in the command bar and save the place:

```lua
require(game.ServerScriptService.Server.World).build()
```

The game keeps a mountain it finds in Workspace. Gates and timing still follow `Mountain.luau`, so leave the pistes roughly where they are.

## Keeping it smooth

- **Streaming.** Players load only the mountain near them. A light mesh of the whole range is always there, so nothing pops out of an empty sky, and the skier keeps going if the snow ahead is late.
- **Frame budget.** Building work is spread over many frames. If the game runs slowly, clouds, spray, glow and shadows step down through three levels, then return. Studio shows the frame time and level in the corner.

## Leaderboards

Best times and gear save once the place is published. To test saving in Studio, turn on **Game Settings > Security > Enable Studio Access to API Services**. Without it, they last for the session.

## Tests

```sh
lune run tests/run
```

The tests ski every run with a bot, check jumps, crashes, timing and gondola clearance, build the horizon, trees, clouds and gear within Roblox's size limits, check that gear and feet stay put on every body type, and drive the real controller and HUD against a stand-in engine. They don't replace a playtest in Studio.
