# Coast

An interactive shoreline study. Procedural waves break on the sand as gulls pass over the water and wind moves the dune grass.

## Explore

- Touch or drag on the water to send out ripples. Tap the sand to scatter grains.
- Tap the speaker or press **M** for the sound of the surf. Audio starts muted.
- Use the light control or **L** to cycle through daylight, sunset and moonlight.
- Use the pause button or **Space** to stop and resume. The scene starts paused when reduced motion is on.
- Tap the scene or move the pointer to bring the controls back. **Escape** hides them.

## Run

Open `index.html` or serve this folder as a static website. No dependencies, build step, remote images, or audio downloads are required. Deploy the `coast` folder as the Vercel project root with the framework set to Other.

## Rendering

`shore.js` generates the landscape and the noise textures. The wave train bends toward the beach, while the leading edge runs up the shallows and drains between swells. WebGL 2 draws the surf and grass. A lower resolution Canvas renderer handles devices without WebGL 2.

`coast.js` draws gulls and touch effects, synthesizes layered filtered noise through Web Audio and handles touch, keyboard, resizing and visibility changes.
