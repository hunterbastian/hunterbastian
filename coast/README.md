# Coast

An interactive shoreline study. Procedural waves break on the sand as gulls pass over the water and wind moves the dune grass.

## Explore

- Touch the water to send out ripples or tap the sand to scatter grains.
- Drag across the shore or use the arrow keys to tilt the camera. The angle holds when you let go. Tap **Drag to tilt** for a preset angle and **Reset view** or **R** to return to the opening view.
- Tap **Sound off** or press **M** for the sound of the surf. Audio starts muted.
- Select daylight, sunset or moonlight in the bottom bar. **L** cycles between them.
- Use the pause button or **Space** to stop and resume. The scene starts paused when reduced motion is on.
- Tap the scene or move the pointer to bring the controls back. **Escape** hides them.

## Develop with Bun

Install [Bun](https://bun.com/) (tested with 1.4.5). From the repository root on the `coast` branch, run

```sh
cd coast
bun run dev
```

Open the local URL printed in the terminal. Coast has no package dependencies.

- `bun test` checks the wave motion and the Canvas fallback.
- `bun run build` bundles the scripts, styles and icon into one offline page. Open `dist/index.html` directly or serve `dist/` on a static host.

## Deploy

Use `coast/` as the Vercel project root with the Other preset. `vercel.json` runs the tests before building and publishes only `dist/`.

## Rendering

`shore.js` generates the landscape and the noise textures. The wave train bends toward the beach, while the leading edge runs up the shallows and drains between swells. WebGL 2 draws the surf and grass. A lower resolution Canvas renderer handles devices without WebGL 2.

`coast.js` projects the expanded shoreline and flying gulls at different depths, draws touch effects, synthesizes layered filtered noise through Web Audio and handles touch, keyboard, resizing and visibility changes.
