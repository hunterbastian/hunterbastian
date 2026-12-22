using System;
using UnityEngine;
using static Wealdfall.Sculpt;

namespace Wealdfall
{
    /// <summary>The smallest walker and the two largest: a raven, a longship and a stave-hall.</summary>
    public static partial class Models
    {
        static readonly Color Tar = new Color(.105f, .085f, .072f), Pine = new Color(.235f, .165f, .105f), Turf = new Color(.17f, .20f, .10f);

        static void Raven(Sculpt s, Color banner)
        {
            Strakes(s, -1.7f, 1.7f, t => .3f + .55f * Sin(Math.PI * t), t => .35f + .55f * Sin(Math.PI * t), t => .45f + .25f * (float)Math.Pow(t, 3), 6, 4, .06f, 2); Deck(s, -1.4f, 1.4f, t => .35f + .45f * Sin(Math.PI * t), .5f, .22f);
            // a high-backed saddle and a small flywheel housing behind it
            s.Box(V3(0, 1.2f, -.72f), V3(.72f, 1.3f, .1f), Quaternion.Euler(-10, 0, 0), Timber, .8f); s.Box(V3(0, .72f, -.42f), V3(.6f, .16f, .5f), Rag); for (int d = -1; d <= 1; d += 2) s.Beam(V3(d * .4f, .5f, -.6f), V3(d * .3f, 2.1f, -.95f), .1f, .12f, TimberDark); s.Beam(V3(-.36f, 1.95f, -.92f), V3(.36f, 1.95f, -.92f), .1f, .12f, Rust); Lamp(s, V3(0, 2.05f, -1.15f), .75f);
            // raven prow: laminated neck, bone brow, iron bill
            s.Beam(V3(0, .25f, 1.2f), V3(0, 1.35f, 1.95f), .34f, .5f, Timber); s.Beam(V3(0, .1f, 1.45f), V3(0, 1.1f, 2.15f), .2f, .3f, TimberDark); s.Rod(V3(-.26f, .8f, 1.62f), V3(.26f, .8f, 1.62f), .16f, .16f, 8, Rust);
            s.Tube(new[] { V3(0, 1.5f, 1.55f), V3(0, 1.65f, 2.05f), V3(0, 1.48f, 2.5f), V3(0, 1.2f, 3.1f), V3(0, .82f, 3.5f) }, new[] { .2f, .34f, .24f, .14f, .015f }, 8, Bone, Iron, .04f); s.Tube(new[] { V3(0, 1.28f, 2.15f), V3(0, 1.1f, 2.75f), V3(0, .92f, 3.15f) }, new[] { .15f, .1f, .01f }, 5, Iron, Iron);
            for (int d = -1; d <= 1; d += 2)
            {
                s.Blob(V3(d * .27f, 1.7f, 2.12f), V3(.05f, .06f, .08f), Glow(Rune), Glow(Rune), 4, 6, 0); Line(s, V3(d * .2f, 1.4f, 1.9f), V3(d * .4f, .75f, .3f), .12f, .02f, 3);
                Fan(s, V3(d * .55f, .95f, -.55f), new[] { V3(d * 1.7f, 4.1f, -1.7f), V3(d * 2.7f, 3.5f, -2.3f), V3(d * 3.2f, 2.5f, -2.8f), V3(d * 3.1f, 1.4f, -3f), V3(d * 2.4f, .5f, -2.8f) }, V3(d * .15f, .05f, -.2f), .07f, banner, Canvas); s.Rod(V3(d * .45f, .95f, -.55f), V3(d * .7f, .95f, -.55f), .2f, .2f, 8, Rust);
            }
            Fan(s, V3(0, .45f, -1.5f), new[] { V3(-.8f, .7f, -3.3f), V3(0, 1f, -3.6f), V3(.8f, .7f, -3.3f) }, V3(0, -.1f, 0), .05f, banner, banner);
        }

        // ---------------------------------------------------------------- northern joinery
        /// <summary>A gilded, coiling wyrm-head finial.</summary>
        static void Wyrm(Sculpt s, Vector3 p, Vector3 fore, float k, Color c)
        {
            var u = V3(0, 1, 0); s.Tube(new[] { p, p + (fore * .7f + u * .35f) * k, p + (fore * 1.05f + u * 1.15f) * k, p + (fore * .85f + u * 1.85f) * k, p + (fore * 1.25f + u * 2.25f) * k }, new[] { .26f * k, .22f * k, .17f * k, .14f * k, .15f * k }, 6, c, c, .05f);
            var h = p + (fore * 1.25f + u * 2.25f) * k; s.Tube(new[] { h, h + (fore * .5f + u * .08f) * k, h + (fore * 1.05f - u * .1f) * k }, new[] { .19f * k, .15f * k, .03f * k }, 5, c, Gold); s.Tube(new[] { h - u * .06f * k, h + (fore * .45f - u * .28f) * k, h + (fore * .8f - u * .36f) * k }, new[] { .1f * k, .08f * k, .02f * k }, 4, c, c);
            s.Tube(new[] { h, h + (fore * -.35f + u * .3f) * k, h + (fore * -.45f + u * .75f) * k }, new[] { .1f * k, .07f * k, .01f * k }, 4, Gold, Gold);
        }
        static void RoundShield(Sculpt s, Vector3 p, Vector3 away, float r, Color c)
        {
            s.Rod(p, p + away * r * .12f, r, r * .97f, 11, c); s.Rod(p + away * r * .1f, p + away * r * .17f, r * 1.04f, r * 1.02f, 11, Iron); s.Rod(p + away * r * .15f, p + away * r * .2f, r * .88f, r * .86f, 11, c); s.Blob(p + away * r * .2f, V3(r * .24f, r * .24f, r * .24f), Iron, Iron, 4, 7, 0);
        }
        /// <summary>Four-sided shingled skirt between two rectangles, on rafter tails.</summary>
        static void Skirt(Sculpt s, Vector3 c, float w0, float l0, float y0, float w1, float l1, float y1, int courses)
        {
            Hip(s, c + V3(0, y0, 0), w0, l0, w1, l1, y1 - y0, courses, Math.Max(.6f, w0 * .2f)); int n = Math.Max(3, (int)(l0 * 1.1f)); for (int d = -1; d <= 1; d += 2) for (int i = 0; i <= n; i++) { float z = Mathf.Lerp(-l0, l0, i / (float)n) * .94f; s.Beam(c + V3(d * w0 * 1.03f, y0 - .12f, z), c + V3(d * w1, y0 + (y1 - y0) * .5f - .2f, z), .16f, .2f, Timber); }
        }
        /// <summary>Steep shingled gable running along Z, with wyrms on the ridge ends.</summary>
        static void Gable(Sculpt s, Vector3 c, float w, float l, float h, int courses, float wyrm) { Roof(s, c, w, l, h, courses, Math.Max(.5f, l * .22f)); for (int e = -1; e <= 1; e += 2) Wyrm(s, c + V3(0, h, e * l * .95f), V3(0, 0, e), wyrm, TimberDark); }
        /// <summary>Wall of upright staves with a carved gold band and small lit windows.</summary>
        static void Staves(Sculpt s, Vector3 c, float w, float l, float y0, float y1, float gap, bool lit)
        {
            s.Box(c + V3(0, (y0 + y1) / 2, 0), V3(w * 2, y1 - y0, l * 2), TimberDark); int nx = Math.Max(2, (int)(w * 2 / gap)), nz = Math.Max(2, (int)(l * 2 / gap)); float r = gap * .2f;
            for (int d = -1; d <= 1; d += 2)
            {
                for (int i = 0; i <= nx; i++) { float x = Mathf.Lerp(-w, w, i / (float)nx); s.Rod(c + V3(x, y0, d * l), c + V3(x, y1, d * l), r, r * .85f, 6, Board(s)); }
                for (int i = 0; i <= nz; i++) { float z = Mathf.Lerp(-l, l, i / (float)nz); s.Rod(c + V3(d * w, y0, z), c + V3(d * w, y1, z), r, r * .85f, 6, Board(s)); if (lit && i < nz && i % 2 == 1) { float zz = z + l / nz; s.Box(c + V3(d * (w + .02f), Mathf.Lerp(y0, y1, .6f), zz), V3(.12f, (y1 - y0) * .3f, gap * .4f), Glow(Ember, .85f)); } }
                s.Box(c + V3(0, Mathf.Lerp(y0, y1, .88f), d * (l + r)), V3(w * 2.04f, (y1 - y0) * .07f, r * 1.4f), Gold); s.Box(c + V3(d * (w + r), Mathf.Lerp(y0, y1, .88f), 0), V3(r * 1.4f, (y1 - y0) * .07f, l * 2.04f), Gold); s.Box(c + V3(d * (w + r), Mathf.Lerp(y0, y1, .3f), 0), V3(r * 1.6f, (y1 - y0) * .06f, l * 2.04f), Timber);
            }
        }
        static void Longship(Sculpt s, Color banner)
        {
            float W(float t) => .5f + 4.3f * (float)Math.Pow(Math.Max(0, Sin(Math.PI * t)), .62); float Top(float t) => 2 + 5.2f * (float)Math.Pow(Math.Abs(t * 2 - 1), 3.2);
            Strakes(s, -17, 17, W, t => 1.2f + 4.4f * (float)Math.Pow(Math.Max(0, Sin(Math.PI * t)), .7), Top, 18, 7, .24f, 2); Deck(s, -11.5f, 12.5f, t => W(.16f + t * .71f) * .97f, 2.02f, .8f);
            // gilded strakes, shields on the rail
            for (int d = -1; d <= 1; d += 2)
            {
                for (int i = 0; i < 20; i++) { float t0 = i / 20f, t1 = (i + 1) / 20f, z0 = -17 + 34 * t0, z1 = -17 + 34 * t1; s.Beam(V3(d * (W(t0) + .3f), Top(t0) - .5f, z0), V3(d * (W(t1) + .3f), Top(t1) - .5f, z1), .16f, .22f, Gold); }
                for (int i = 0; i < 7; i++) { float t = .2f + i * .1f; RoundShield(s, V3(d * (W(t) + .5f), Top(t) + .35f, -17 + 34 * t), V3(d, 0, 0), .98f, i % 3 == 0 ? Bone : i % 3 == 1 ? banner : TimberDark); }
            }
            // the wyrm at the prow
            var neck = new[] { V3(0, 3f, 15), V3(0, 7f, 18f), V3(0, 11.5f, 18.6f), V3(0, 15.5f, 17.6f), V3(0, 18.5f, 18.4f) }; s.Tube(neck, new[] { 1.9f, 1.55f, 1.25f, 1.05f, 1.15f }, 10, TimberDark, Timber, .04f, .72f);
            for (int i = 0; i < 9; i++) { float t = i / 8f * 3.99f; int k = (int)t; Vector3 p = Vector3.Lerp(neck[k], neck[k + 1], t - k); float w = 1.5f - i * .045f; s.Tube(new[] { p + V3(-w * .74f, .1f, .35f), p + V3(0, -.35f, w * .98f), p + V3(w * .74f, .1f, .35f) }, new[] { .1f, .16f, .1f }, 4, Gold, Gold); s.Rod(p + V3(0, .1f, -w * .7f), p + V3(s.R(-.3f, .3f), 1.5f, -w * .8f - 1.5f), .2f, .01f, 4, Iron); }
            var h = V3(0, 18.9f, 18.6f); s.Tube(new[] { h + V3(0, .1f, -1.4f), h + V3(0, .55f, .3f), h + V3(0, .35f, 2.4f), h + V3(0, .1f, 4.4f), h + V3(0, .25f, 5.4f) }, new[] { .9f, 1.35f, .95f, .72f, .3f }, 9, Timber, TimberDark, .05f, .85f); s.Tube(new[] { h + V3(0, -.5f, -.4f), h + V3(0, -1.5f, 1.8f), h + V3(0, -1.75f, 4f) }, new[] { .8f, .55f, .18f }, 7, Timber, TimberDark, .05f, .9f); s.Blob(h + V3(0, -.5f, 1.4f), V3(.45f, .35f, 1.3f), Glow(Ember), Glow(Ember), 5, 7, .1f);
            for (int d = -1; d <= 1; d += 2) { for (int i = 0; i < 8; i++) { float z = 1.2f + i * .52f; s.Rod(h + V3(d * .52f, -.2f, z), h + V3(d * .5f, -.95f - (i % 3 == 0 ? .4f : 0), z + .1f), .12f, .01f, 4, Bone); s.Rod(h + V3(d * .38f, -1.25f, z - .1f), h + V3(d * .42f, -.7f, z), .1f, .01f, 4, Bone); } s.Blob(h + V3(d * .98f, .95f, 1.1f), V3(.2f, .24f, .36f), Glow(Ember), Glow(Ember), 4, 7, 0); s.Tube(new[] { h + V3(d * .7f, 1.2f, -.2f), h + V3(d * 1.5f, 2.3f, -1.8f), h + V3(d * 1.4f, 3.9f, -3.2f), h + V3(d * .9f, 5.6f, -3.2f) }, new[] { .42f, .36f, .24f, .02f }, 7, Bone, Bone, .05f); s.Box(h + V3(d * .8f, 1.35f, 1.1f), V3(.7f, .3f, 1.6f), Quaternion.Euler(10, 0, d * -16), Gold); }
            // the stern curls up like a tail
            s.Tube(new[] { V3(0, 3f, -15), V3(0, 7.5f, -18.2f), V3(0, 12.5f, -18.4f), V3(0, 16f, -16f), V3(0, 15.6f, -13.6f), V3(0, 13.8f, -13.8f) }, new[] { 1.7f, 1.3f, .95f, .7f, .45f, .12f }, 9, TimberDark, Timber, .04f, .7f);
            // two reefed sails, high enough to see and shoot under
            s.Tube(new[] { V3(0, 0, .8f), V3(0, 12, .7f), V3(0, 27, .3f) }, new[] { .7f, .56f, .3f }, 8, Timber, TimberGrey, .04f); s.Rod(V3(0, 26.6f, .3f), V3(0, 29, .3f), .16f, .01f, 5, Gold); for (int i = 0; i < 4; i++) s.Rod(V3(0, 5 + i * 5, .75f - i * .1f), V3(0, 5.5f + i * 5, .75f - i * .1f), .72f - i * .08f, .72f - i * .08f, 8, Rust);
            SquareSail(s, V3(-9.2f, 21f, 1.2f), V3(9.2f, 21f, 1.2f), 9f, V3(0, 0, 3.4f), 12, 7, banner, Canvas, .34f); SquareSail(s, V3(-5.4f, 26f, .9f), V3(5.4f, 26f, .9f), 4.2f, V3(0, 0, 1.8f), 8, 4, Canvas, banner, .24f);
            s.Rod(V3(0, 22.6f, .5f), V3(0, 23.3f, .5f), 1.3f, 1.5f, 9, Timber); // crow's nest
            for (int d = -1; d <= 1; d += 2)
            {
                for (int e = -1; e <= 1; e += 2) Line(s, V3(0, 24.5f, .4f), V3(d * 4.4f, 2.6f, e * 7.5f + .5f), 0, .06f, 2); Truss(s, V3(d * 4.3f, 2.4f, .8f), V3(d * .5f, 21f, .5f), V3(0, 0, 1), 1f, .3f, .1f, 9, Rope); Line(s, V3(d * 9f, 20.8f, 1.2f), V3(d * 3.9f, 3f, -6f), .4f, .05f, 4);
                Fan(s, V3(d * 3f, 3.4f, -11.2f), new[] { V3(d * 7.4f, 13f, -16.5f), V3(d * 10f, 10f, -18.5f), V3(d * 11f, 6.4f, -19.5f), V3(d * 10f, 2.6f, -19.5f) }, V3(d * .7f, .2f, -.8f), .26f, banner, Canvas); Lamp(s, V3(d * 2.4f, 6.4f, -5f), 2);
            }
            // the skipper's hall
            var c = V3(0, 0, -9); Staves(s, c, 2.5f, 3.2f, 1.9f, 5f, .8f, true); Skirt(s, c, 3.6f, 4.3f, 4.7f, 1.9f, 2.6f, 6.6f, 4); Storey(s, c + V3(0, 6.4f, 0), 1.8f, 2.5f, 2, 2, 3, Plaster, .85f); Gable(s, c + V3(0, 8.3f, 0), 2.5f, 3.2f, 3.6f, 6, .95f); Lancet(s, c + V3(0, 2f, 3.3f), V3(1, 0, 0), V3(0, 0, 1), 1.1f, 2.4f, 1); Chimney(s, c + V3(-1.5f, 6, -2.2f), 6.4f, .42f);
        }

        static void Hall(Sculpt s, Color banner)
        {
            // a root-bound hill of timber for a pelvis, and a jetty all round
            Strakes(s, -9.5f, 11, t => 3.4f + 4.2f * Sin(Math.PI * t), t => 2.4f + 4f * Sin(Math.PI * t), t => 1.6f, 11, 6, .32f, 2); Deck(s, -10, 11, t => 7.75f, 1.8f, 1); for (int d = -1; d <= 1; d += 2) for (int i = 0; i < 6; i++) s.Beam(V3(d * 7.6f, 1.6f, -9 + i * 3.7f), V3(d * 5.4f, -2f, -8 + i * 3.4f), .34f, .4f, TimberDark);
            var c = V3(0, 0, -1);
            Staves(s, c, 5.6f, 7.4f, 1.9f, 7.4f, 1.1f, true); Skirt(s, c, 7.5f, 9.3f, 6.6f, 4.3f, 6f, 10.6f, 6); Staves(s, c, 4f, 5.7f, 10.2f, 13.6f, 1, true); Skirt(s, c, 5.4f, 7.1f, 13f, 2.9f, 4.4f, 16.6f, 5);
            Staves(s, c, 2.7f, 4.1f, 16.2f, 19f, .9f, true); Gable(s, c + V3(0, 18.7f, 0), 3.8f, 5.3f, 6.4f, 8, 1.7f); Staves(s, c, 1.35f, 1.35f, 22.5f, 27.4f, .7f, true); Skirt(s, c, 2.2f, 2.2f, 26.8f, 1f, 1f, 29.2f, 3); Staves(s, c, .85f, .85f, 28.8f, 31f, .55f, true); Hip(s, c + V3(0, 30.8f, 0), 1.35f, 1.35f, .04f, .04f, 8.4f, 10, .6f); s.Rod(c + V3(0, 39f, 0), c + V3(0, 41.6f, 0), .16f, .02f, 5, Gold);
            // porch gables on every side, each with its wyrms
            for (int d = -1; d <= 1; d += 2)
            {
                { var g = c + V3(d * 6.1f, 7.1f, 0); s.Beam(g, g + V3(0, 3.6f, 0), .3f, .3f, TimberDark); for (int e = -1; e <= 1; e += 2) { Shingles(s, g + V3(-d * 1.8f, .1f, e * 1.7f), g + V3(d * 1f, .1f, e * 1.7f), g + V3(d * 1f, 3.4f, 0), g + V3(-d * 1.8f, 3.4f, 0), 5, .7f, .1f); s.Beam(g + V3(d * 1f, -.1f, e * 1.8f), g + V3(d * 1f, 3.8f, -e * .15f), .2f, .28f, Timber); } Wyrm(s, g + V3(d * .8f, 3.4f, 0), V3(d, 0, 0), .95f, TimberDark); s.Box(g + V3(d * .75f, 1.3f, 0), V3(.1f, 1.1f, .7f), Glow(Ember, .9f)); }
                Rail(s, 1.3f, 1.5f, V3(d * 7.5f, 1.95f, -9.8f), V3(d * 7.5f, 1.95f, -2.2f)); Lamp(s, V3(d * 7.2f, 6.6f, 8f), 2.4f); Lamp(s, V3(d * 7.2f, 6.6f, -9.8f), 2.4f); Chimney(s, c + V3(d * 3.2f, 9.5f, -5.2f), d > 0 ? 9.5f : 8, .62f);
                Fan(s, V3(d * 5.4f, 9.5f, -6.4f), new[] { V3(d * 10f, 24f, -11f), V3(d * 13.4f, 20.5f, -13f), V3(d * 15f, 15.6f, -14.4f), V3(d * 14.4f, 10.4f, -15f), V3(d * 11.6f, 5.6f, -14.6f) }, V3(d * .9f, .3f, -1.2f), .34f, banner, Canvas);
                Tatter(s, V3(d * 7.9f, 1.4f, -8f), V3(d * 7.9f, 1.4f, -4.5f), 11, V3(d * 1.6f, 0, -3), banner, 6);
            }
            // the door is a mouth: carved portal, hearth-light, and a giant's skull nailed above it
            var f = c + V3(0, 1.95f, 7.5f); for (int d = -1; d <= 1; d += 2) { s.Tube(new[] { f + V3(d * 1.9f, 0, .3f), f + V3(d * 2.1f, 2, .4f), f + V3(d * 1.6f, 4, .4f), f + V3(d * .5f, 5.2f, .5f), f + V3(-d * .6f, 5.6f, .6f) }, new[] { .42f, .34f, .3f, .24f, .06f }, 7, Gold, Gold, .08f); s.Tube(new[] { f + V3(d * 2.5f, 0, .2f), f + V3(d * 2.3f, 2.4f, .5f), f + V3(d * 2.6f, 4.4f, .3f) }, new[] { .3f, .36f, .2f }, 6, TimberDark, Timber, .1f); }
            s.Sheet(f + V3(-1.5f, 0, .12f), f + V3(1.5f, 0, .12f), f + V3(1.3f, 3.4f, .12f), f + V3(-1.3f, 3.4f, .12f), Glow(Ember, .95f)); s.Sheet(f + V3(-1.3f, 3.4f, .12f), f + V3(1.3f, 3.4f, .12f), f + V3(0, 4.8f, .12f), f + V3(0, 4.8f, .12f), Glow(Ember, .95f)); for (int i = 0; i < 4; i++) s.Beam(f + V3(-1.1f + i * .73f, 0, .2f), f + V3(-1.1f + i * .73f, 4.1f, .2f), .13f, .1f, Iron);
            var m = c + V3(0, 9.6f, 8.2f); s.Tube(new[] { m + V3(0, .9f, -1.4f), m + V3(0, .8f, .4f), m + V3(0, -.3f, 2.4f), m + V3(0, -1.1f, 3.8f) }, new[] { .9f, 1.35f, .8f, .28f }, 9, Bone, Bone, .05f); for (int d = -1; d <= 1; d += 2) { s.Blob(m + V3(d * .85f, .95f, 1f), V3(.4f, .44f, .5f), Char, Char, 5, 8, .05f); s.Blob(m + V3(d * 1f, .95f, 1.15f), V3(.16f, .18f, .22f), Glow(Ember), Glow(Ember), 4, 6, 0); s.Tube(new[] { m + V3(d * .8f, 1.6f, 0), m + V3(d * 2.8f, 2.6f, -.4f), m + V3(d * 4.4f, 4.8f, .6f), m + V3(d * 4.2f, 7.4f, 2.2f) }, new[] { .52f, .46f, .32f, .02f }, 8, Bone, Bone, .05f); for (int i = 0; i < 5; i++) s.Rod(m + V3(d * .4f, -.55f - i * .16f, 2f + i * .36f), m + V3(d * .42f, -1.4f - i * .14f, 2.1f + i * .36f), .13f, .02f, 4, Bone); }
        }
    }
}
