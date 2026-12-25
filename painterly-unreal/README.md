# Painterly Cliffs (Unreal Engine 5)

The Godot scene and paint effect, rebuilt for Unreal. No C++: a script assembles it in the editor.

**Status:** not yet opened in Unreal. The shaders compile with Microsoft's DXC, the compiler Unreal uses, and were
run on this scene in a browser. The script was run against a mock of Unreal's Python API, and every
name it uses was checked against the 5.9 docs. The Mac launcher was tested with a stand-in for the editor. Expect that a first run could still need a fix.

## Launch it on a Mac

Needs macOS 14.5 or newer, 16 GB of memory, and the newest Unreal Engine 5 (5.9 as of December 2026) from the Epic Games Launcher.

```sh
bash launch_mac.command
```

It finds your newest Unreal, makes a project in `~/UnrealProjects/PainterlyCliffs` from the Third Person template, builds
the scene (Unreal opens and closes once), and reopens it on the level. Then press **Play**. Later runs skip straight to opening it.
`--check` shows what it found without changing anything. `--rebuild` builds the scene again after you edit the shaders.

## Or set it up by hand

1. In Unreal 5.4 or newer, create a **Third Person** project (Blueprint). It gives you a character to walk around with.
2. **Edit > Plugins**: make sure **Python Editor Script Plugin** is on. Restart if asked.
3. **Tools > Execute Python Script…** and choose `build_painterly_cliffs.py`. Leave it in this folder, because it reads the files next to it.
4. Press **Play**.

Everything lands in `/Game/PainterlyCliffs`. Running the script again rebuilds the materials and the level.
If it stops, the reason is in **Window > Output Log**.

## Tune the paint

Open `MI_Painterly`, tick a setting and drag it.

| Setting | What it does |
| --- | --- |
| BrushSize | Size of the smear, in pixels at 1080p |
| Flatness | Low keeps texture, high gives flat poster colour |
| DetailSize, DetailThreshold | Which small marks count as detail |
| LightDetail, DarkDetail | How much of those marks come back |
| Ink | Extra darkening on dark marks |
| Saturation | Colour strength of the paint |
| DebugView | 0 painted, 1 paint only, 2 detail mask, 3 original |

To use the effect in another level, add `MI_Painterly` to a Post Process Volume under
**Rendering Features > Post Process Materials**.

## What differs from Godot

- The effect is one pass instead of nine, sampling 137 points per pixel. It looks very close, with slightly crisper rock cracks.
- It runs after tonemapping, so the settings aren't interchangeable with the Godot ones.
- The sky, clouds and light are Unreal's own.
- The sea's surface is flat, with waves in the shading only.

If it runs slowly, delete `PC_Clouds` first, then lower the screen percentage.

## Files

| File | |
| --- | --- |
| `launch_mac.command` | One-step launch on a Mac |
| `build_painterly_cliffs.py` | Builds the materials and level |
| `painterly_cliffs.glb` | Cliffs, boulders and sea. Also opens in Blender, Unity and Godot |
| `shaders/` | The code inside each material's Custom node |
| `tools/make_glb.mjs` | Regenerates the model from the browser version's terrain |
