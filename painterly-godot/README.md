# Painterly Cliffs (Godot 4.6)

A graphic painterly post-process for Godot, built as a `CompositorEffect`, plus a small demo
scene to walk around in: sea cliffs, stacks, faceted boulders, and a white capsule.

![Original, painterly, base paint and detail mask](preview.jpg)

The pipeline has two passes:

1. **Guided blur for the base paint.** A guided filter (He et al. 2010) uses the frame's own
   luminance as its guide. Wherever the local variance is low compared with `ε`, texture
   collapses into flat colour. Strong luminance edges have high variance, so they survive.
2. **Difference of Gaussians for detail.** `G(σ) − G(kσ)` of the original luminance.
   Positive values mark light details: glints, foam and lit edges. Negative values mark dark
   details: cracks, crevices and contact shadows. Each mask puts the *original* pixels back over
   the paint, one direction only. Light details can only brighten the paint, and dark details can
   only darken it.

## Run it

1. Open the `painterly-godot` folder in **Godot 4.6** (4.3 or later should work) with the
   **Forward+** or **Mobile** renderer. Compatibility mode has no compositor effects.
2. Press **F5**.

| Key | Action |
| --- | --- |
| WASD / mouse / Space / Shift | Move, look, jump, run |
| Tab | Toggle the effect |
| 1 / 2 / 3 / 4 | Final / base paint only / detail mask / original |
| H | Hide the help text |
| Esc | Release the mouse |

The effect also runs in the editor viewport. Select `WorldEnvironment → Compositor →
Painterly` to tune it live.

## Use it in your own project

Copy `painterly/` into your project. Then, on a `WorldEnvironment` or a `Camera3D`:
**Compositor → New Compositor → Compositor Effects → Add → New PainterlyEffect**.

| Parameter | What it does |
| --- | --- |
| `blur_radius` | Brush size, in pixels at 1080p (scales with resolution) |
| `blur_epsilon` | Edge threshold. Low keeps texture, high gives flat poster colour |
| `saturation` | Saturation of the paint layer |
| `detail_sigma`, `detail_ratio` | Scale of the DoG detail (narrow σ, and the wide-to-narrow ratio) |
| `detail_threshold`, `detail_softness` | How strong a DoG edge must be to count as detail |
| `light_detail`, `dark_detail` | How much light / dark detail comes back |
| `ink` | Extra darkening on dark details |
| `view_mode` | Debug views |

The effect runs after transparents and before tonemapping, on HDR colour. Each frame it makes
9 compute dispatches, all separable or per-pixel.

| File | Pass |
| --- | --- |
| `guided_prep.glsl` | Packs `p, I, I·p, I²` |
| `box_blur.glsl` | Box means, ×4 |
| `guided_coef.glsl` | `a = cov(I,p) / (var(I)+ε)`, `b = mean(p) − a·mean(I)` |
| `dog_blur.glsl` | Two Gaussians at once, ×2 |
| `composite.glsl` | `q = mean(a)·I + mean(b)`, then the detail masks |

## Notes

- **The assets matter most.** The post-process can only take detail away, so the scene needs
  rich, high-contrast texture for it to remove. In the demo:
  - fine noise in the grass gets smeared into strokes;
  - thin cracks in the rock survive as dark detail;
  - sharp ripples on the water survive as glints.
- Everything in the world is procedural (`world/`), so there are no imported textures or
  models. Swap in your own art and the effect carries over.
- With large radii, the guided filter leaves a soft halo along very high-contrast edges. That
  can look painterly. To reduce it, lower `blur_radius` or `blur_epsilon`.
