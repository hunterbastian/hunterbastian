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

Gamepad and touch steer with the thumbstick.

## The gondola

Ski or walk into either station and use the prompt, or press G anywhere in the village or at the summit. The next cabin is never more than six seconds away. You step in, ride for just under a minute, and step out at the other end. On the way, A / D turn the view and W / S tilt it. R skips the ride.

Cabins can be shared. Cabin speed, spacing and station speed are under `Config.Lift`.

## Timing

A run counts when you cross its start and finish. Each missed gate adds 3 seconds.

## Where things are

| To change | Edit |
| --- | --- |
| Speed, turning, medals, run names, colours | `src/shared/Config.luau` |
| The shape of the mountain and pistes | `src/shared/Mountain.luau` |
| How skiing feels | `src/shared/SkiPhysics.luau` |
| Trees, gates, markers | `src/server/Scenery.luau` |
| Village, stations, summit | `src/server/Village.luau` |
| The gondola's route and motion | `src/shared/LiftPath.luau` |
| Body poses | `src/client/SkierPose.luau` |
| Interface | `src/client/Hud.luau` |
| Light and haze | `default.project.json` |

For live editing, run `rojo serve` and connect with the Rojo plugin in Studio.

### Sculpting by hand

To edit the mountain in Studio instead of generating it, run this once in the command bar and save the place:

```lua
require(game.ServerScriptService.Server.World).build()
```

The game keeps a mountain it finds in Workspace. Gates and timing still follow `Mountain.luau`, so leave the pistes roughly where they are.

## Leaderboards

Best times save once the place is published. To test saving in Studio, turn on **Game Settings > Security > Enable Studio Access to API Services**. Without it, times last for the session.

## Tests

```sh
lune run tests/run
```

The tests ski every run with a bot, check jumps, crashes, timing and gondola clearance, and drive the real controller and HUD against a stand-in engine. They don't replace a playtest in Studio.
