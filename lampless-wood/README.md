# The Lampless Wood

An open-world dark fantasy game that runs in the browser, drawn to look like a
plate from an old illustrated storybook: somewhere between Gustave Doré's
engravings and Ridley Scott's *Legend*.

The sun has gone down for the last time. You ride through five regions with a
lantern and a little oil, relight the five great lamps, and stay ahead of the
Hollow Men.

## Run it

No build step. Serve the folder and open it:

```bash
cd lampless-wood
python3 -m http.server 8000
# then visit http://localhost:8000
```

three.js 0.159 and two typefaces load from CDNs. Everything else, every model,
texture and sound, is generated in code when the page loads.

## Controls

| | Keyboard and mouse | Touch | Gamepad |
|---|---|---|---|
| Ride | W A S D or arrows | left thumb | left stick |
| Gallop | Shift | push the thumb all the way | right trigger |
| Look | drag, wheel to zoom | right thumb | right stick |
| Jump | Space | button | A |
| Raise the lantern | F | button | X |
| Call the unicorn | C | button | Y |
| Kindle a lamp | E | button | B |
| Map, sound | M, N | buttons | |

Progress saves in this browser.

## How it is put together

- `js/ink.js` is the look. Surfaces are lit normally, then redrawn as strokes that
  follow each form and stay about the same width on screen at any distance. A last
  pass inks silhouettes from depth and prints the frame with grain.
- `js/flora.js` and `js/steed.js` model the trees, caps, ruins, horse, rider and
  Hollow Men. The horse is a set of capsules melted together, skinned and given
  a gait.
- `js/world.js` holds the regions, the roads, the terrain and what grows where.
- `js/game.js` is input, riding, the hunt, the lamps, the story and the map.
- `js/sound.js` synthesises the wind, hooves and music box.

## Test

`node smoke-test.mjs` (needs Playwright) plays the game from start to finish
without a screen and fails on any page error.
