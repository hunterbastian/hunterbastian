# Wealdfall

A dark-fantasy, MMO-style game for Unity. You are a warden of the Green March, a wide grassland ringed by mountains.
You drive a walking timber machine, gather timber, iron and bloom to fit weapons to it, and bring down three giant beasts.
Play alone, or host a march for up to 32 people.

The world, creatures, machines, names and words are original to this project.

> **Not yet run in Unity.** It was written on a machine without the Editor. See *What was checked* below, and expect to
> fix small things the first time you press Play.

## Open it

1. Install **Unity 6.3 LTS** (6000.3) from Unity Hub. Add *iOS Build Support* if you want the iPhone version.
2. In Hub: **Add > Add project from disk**, and pick this `wealdfall` folder. Accept if it offers another 6.3 patch.
3. On first open the project sets itself up and makes a scene, `Assets/Wealdfall/March.unity`. Open it and press **Play**.

If something looks off, run **Wealdfall > Set up project** from the menu bar. After the first open, commit the `.meta` files
Unity makes.

## Controls

| | On foot | In the walker |
|---|---|---|
| WASD, Shift | walk, run | drive, stride |
| Space | roll | leap |
| Left / right mouse | strike / guard | fire / ward |
| Q | heavy blow | ram |
| E | open the workshop, next to your walker | the walker's own skill |
| R | drink a draught | mend |
| F | use, climb up | climb down |
| Tab, M, Enter, Esc | lock on, map, chat, pause | the same |

iPhones get on-screen buttons and a thumb stick.

## Walkers

| | Size | Weapon mounts | |
|---|---|---|---|
| Rook | small | 1 | two-legged scout with canvas wings |
| Palfrey | medium small | 2 | four-legged stag, best on the ram |
| Steeple | medium | 3 | the two-legged bell tower you start with |
| Bastion | medium | 4 | a small fortress-town on six legs |
| Wyrmkeel | medium large | 5 | an eight-legged longship; slay one giant first |
| Stavehall | large | 7 | a walking stave-hall, as big as the largest giant; slay two first |

## Playing together

**Host a march** on the title page, then others enter your computer's address under **Join a march**. The port is 7777 (TCP).
For a march that stays up without a player, run `dotnet run --project Server -- 7777`. Over the internet you need to
forward that port. There are no accounts and no anti-cheat, so play with people you know.

## Your own models and sound

- **Blender models:** put a mesh in `Assets/Wealdfall/Resources/Models/` with the same name as the part it replaces, for
  example `raptor_skull`, and the game uses it instead.
- **ElevenLabs audio:** see [Tools/elevenlabs](Tools/elevenlabs/README.md). Without it the game makes its own sounds and
  shows the spoken lines as subtitles. Read the licence notes there before you sell anything. The key never goes in the game.

## Good to know

- It uses Unity's **Built-in Render Pipeline**, which Unity is phasing out in favour of URP. It works in 6.3 LTS; moving to
  a much newer Unity means rewriting the six shaders.
- Quality has four levels in the pause menu. iPhones start on the lowest, 8 GB Macs on the second, larger ones on the third.
  Grass and shadow distance shrink by themselves when the frame rate drops.

## What was checked

| | How to run it |
|---|---|
| A bot plays the real game code from the title to the last giant, uses every walker and weapon, dies, plays by touch, and hosts for a second player | `dotnet run --project Tests/Play -c Release -- Assets/Wealdfall` |
| Networking, 89 checks | `dotnet run --project Tests/Net -c Release` (run it alone; it measures time) |
| Shaders pass a syntax check with stand-ins for Unity's headers | `python3 Tests/Shaders/check.py` |
| Models drawn in a browser with a copy of the lighting | `Tests/Preview` |

The scripts also compile against Unity 2021.3's own libraries. **Not checked:** anything in the Unity Editor itself, frame rate on
a real Mac or iPhone, the Mac and iPhone builds, and how the audio sounds.
