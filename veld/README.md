# VELD

An original creature-evolution game for Roblox (working title). This is
**Milestone 1**: procedural creatures that walk believably, whatever body you
give them.

- A creature is data: a spine with a radius at each point, plus leg pairs
  attached along it.
- The body is a chain of overlapping spheres along the spine; legs are
  two-bone IK with feet planted on the ground.
- Gait timing comes from leg count and leg length. Two legs alternate, four
  trot, six use a tripod gait, eight ripple. Longer legs step slower and
  cover more ground.
- The body bobs and sways with each step and banks into turns. The neck and
  tail have spring follow-through, so they swing and settle.
- A creature lab panel changes leg count, leg length, spine length and body
  thickness live, plus three presets: biped, quadruped and hexapod.
- Multiplayer from the start: every player who joins spawns their own
  creature and sees everyone else's.

## Play it in Roblox Studio

1. Open `build/VELD.rbxlx` (double-click it, or **File → Open from File** in Studio).
2. Press **Play** (F5).
3. Walk with **WASD**, jump with **Space**, right-drag to look and scroll to
   zoom. On a phone or in Studio's device emulator you get Roblox's thumbstick
   and jump button.
4. Use the **creature lab** panel in the top-right corner. On narrow screens it
   starts folded; tap **+** to open it.

To try it on your phone: **File → Publish to Roblox** as a private
experience, then open it from the Roblox app on your phone, signed in to the
same account.

## Tuning the walk

Every feel value is an attribute on **ReplicatedStorage → Tuning**. While
playing, select it in the Explorer and edit the values under *Attributes* in
the Properties panel; the walk picks up changes immediately. Defaults live in
`src/shared/TuningDefaults.luau`, and their values are copied into
`default.project.json`.

| Attribute | What it does |
| --- | --- |
| `StepHeight` | How high a foot lifts, as a share of leg length |
| `StepTrigger` | How far a foot lags before it steps (1 = one full stride) |
| `LeadTime` | How far ahead a foot lands, in step durations |
| `StepSpeed` | Speeds steps up (above 1) or slows them down |
| `SettleDistance` | When standing, how far off a foot can be before it re-plants |
| `BobAmount` | How much the body dips while feet are in the air |
| `SwayAmount` | Side-to-side spine wave while walking |
| `TurnLean` | How far the tail swings out on turns |
| `TurnBank` | How much the body leans into turns |
| `TailStiffness`, `TailDamping` | Tail follow-through spring |
| `NeckStiffness`, `NeckDamping` | Neck follow-through spring |
| `BeadSpacing` | Body smoothness; smaller means more spheres |
| `WalkSpeedScale` | Multiplies the walk speed derived from leg length |

## Working on the code

The game is kept as plain Luau files and built into a place file with
[Rojo](https://rojo.space).

```
src/shared/   creature data, body derivation and the walk (no Roblox APIs, so it is testable)
  Def.luau            creature data format and the three presets
  Body.luau           ride height, leg sockets, foot rest spots, gait groups, timing, parts
  Motion.luau         foot planting, stepping, IK, bob and sway, neck and tail springs
  TuningDefaults.luau every feel value
src/client/   draws every player's creature, and the creature lab panel
src/server/   spawns each player as an invisible capsule sized to their creature
src/character/Animate.client.luau   turns off Roblox's default humanoid animations
tests/        headless tests that run in Lune, without Roblox
```

How it fits together: Roblox moves an invisible capsule (a Humanoid with only
a root part) for each player, which provides movement, physics, networking and
the built-in controls. Each client draws every creature on top of its capsule,
every frame. A player's creature is stored as a small JSON attribute on the
Player (`CreatureParams`), and the server checks anything a client sends.

**Live sync (optional).** Install the Rojo plugin in Studio, run `rojo serve`
in this folder, and connect from the plugin. File changes then appear in
Studio as you save.

**Build the place file:**

```bash
rojo build -o build/VELD.rbxlx
```

**Run the tests** (needs [Lune](https://lune-org.github.io/docs)):

```bash
lune run tests/run                               # walks every preset and 36 random bodies
lune run tests/playtest build/VELD.rbxlx         # runs the real server and client scripts headlessly
```

`tests/run` walks each body through standing, walking, turning, stopping and
jumping, and fails on bad numbers, sliding feet, stretched bones, legs that
cannot reach, gaits that fall out of step, or a missing tail follow-through.

`tests/playtest` loads the built place and runs the actual scripts against
Lune's copy of Roblox's API database, which rejects unknown properties and
enums. It spawns a player, walks, jumps, presses every preset button, drags a
slider, changes a tuning value and adds a second player. It cannot show what
Roblox renders, so look at it in Studio too.

## What's original

Everything here is made for VELD: the creatures, presets, names, UI and
code. Nothing is copied from any other game.
