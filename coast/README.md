# Coast

An interactive shoreline study. Procedural waves break on the sand as gulls pass over the water and wind moves the dune grass.

## Explore

- Touch the water to send out ripples or tap the sand to scatter grains.
- Drag across the shore or use the arrow keys to tilt the camera. The angle holds when you let go. Tap **Drag to tilt** for a preset angle and **Reset view** or **R** to return to the opening view.
- Tap **Sound off** or press **M** for the sound of the surf. Audio starts muted.
- Select daylight, sunset or moonlight in the bottom bar. **L** cycles between them.
- Use the pause button or **Space** to stop and resume. The scene starts paused when reduced motion is on.
- Tap the scene or move the pointer to bring the controls back. **Escape** hides them.

## Run

Open `index.html` or serve this folder as a static website. No dependencies, build step, remote images, or audio downloads are required. Deploy the `coast` folder as the Vercel project root with the framework set to Other.

## Rendering

`shore.js` generates the landscape and the noise textures. The wave train bends toward the beach, while the leading edge runs up the shallows and drains between swells. WebGL 2 draws the surf and grass. A lower resolution Canvas renderer handles devices without WebGL 2.

`coast.js` projects the expanded shoreline and flying gulls at different depths, draws touch effects, synthesizes layered filtered noise through Web Audio and handles touch, keyboard, resizing and visibility changes.
