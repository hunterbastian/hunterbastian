using System;
using UnityEngine;
using static Wealdfall.Sculpt;

namespace Wealdfall
{
    /// <summary>The war-walkers: timber machines that carry a piece of home on their backs, driven by gears, rope and canvas.</summary>
    public static partial class Models
    {
        internal static readonly Color Char = new Color(.125f, .10f, .085f), Wax = new Color(.62f, .57f, .44f), Rag = new Color(.20f, .175f, .145f);
        static float Sin(double a) => (float)Math.Sin(a);
        static float Cos(double a) => (float)Math.Cos(a);

        // ---------------------------------------------------------------- fittings
        /// <summary>War-torn cloth hung from a bar: narrow strips, each rotted to its own length.</summary>
        internal static void Tatter(Sculpt s, Vector3 a, Vector3 b, float drop, Vector3 blow, Color c, int strips = 6)
        {
            for (int i = 0; i < strips; i++)
            {
                Vector3 p = Vector3.Lerp(a, b, i / (float)strips), q = Vector3.Lerp(a, b, (i + .96f) / strips); float len = drop * s.R(.5f, 1.05f), w = s.R(-.12f, .12f);
                for (int k = 0; k < 3; k++)
                {
                    float t0 = k / 3f, t1 = (k + 1) / 3f, thin = k == 2 ? s.R(.15f, .7f) : 1; Vector3 Hang(Vector3 o, float t) => o + V3(0, -len * t, 0) + blow * (t * t) + V3(w * Sin(t * 5), 0, w * t);
                    Vector3 p1 = Hang(p, t1), q1 = Hang(q, t1); if (k == 2) q1 = Vector3.Lerp(p1, q1, thin);
                    s.Sheet(Hang(p, t0), Hang(q, t0), q1, p1, k == 2 ? Color.Lerp(c, Rag, .55f) : c);
                }
            }
        }
        /// <summary>A long war banner on a leaning pole.</summary>
        internal static void Standard(Sculpt s, Vector3 foot, float height, float lean, float drop, Color c)
        {
            Vector3 top = foot + V3(0, height, -lean); s.Rod(foot, top, .09f, .05f, 5, Char); s.Rod(top, top + V3(0, .9f, -.1f), .09f, .01f, 4, Iron);
            s.Beam(top + V3(-.95f, -.25f, 0), top + V3(.95f, -.25f, 0), .07f, .07f, Char); Tatter(s, top + V3(-.85f, -.3f, 0), top + V3(.85f, -.3f, 0), drop, V3(0, 0, -drop * .35f), c, 5);
        }
        internal static void Chain(Sculpt s, Vector3 a, Vector3 b, float sag)
        {
            int n = Math.Max(3, (int)((b - a).magnitude / .34f)); Vector3 last = a;
            for (int i = 1; i <= n; i++) { float t = i / (float)n; Vector3 p = Vector3.Lerp(a, b, t) - V3(0, 4 * sag * t * (1 - t), 0); s.Beam(last, p, i % 2 == 0 ? .11f : .04f, i % 2 == 0 ? .04f : .11f, Iron); last = p; }
        }
        internal static void Candles(Sculpt s, Vector3 p, int n, float spread)
        {
            for (int i = 0; i < n; i++) { float a = i * 2.4f, r = spread * (float)Math.Sqrt((i + .5f) / n), h = s.R(.16f, .5f); var q = p + V3(Cos(a) * r, 0, Sin(a) * r); s.Rod(q, q + V3(0, h, 0), .075f, .055f, 5, Wax); s.Rod(q + V3(0, h + .02f, 0), q + V3(0, h + .2f, 0), .035f, .004f, 4, Glow(Ember)); }
        }
        /// <summary>A thin gothic spirelet with thorned edges.</summary>
        internal static void Pinnacle(Sculpt s, Vector3 p, float w, float h, Color c)
        {
            s.Box(p + V3(0, h * .16f, 0), V3(w, h * .32f, w), c); s.Box(p + V3(0, h * .33f, 0), V3(w * 1.35f, h * .035f, w * 1.35f), DarkStone); s.Rod(p + V3(0, h * .34f, 0), p + V3(0, h, 0), w * .62f, .01f, 4, c);
            for (int i = 0; i < 3; i++) for (int d = 0; d < 4; d++) { float t = .45f + i * .16f, r = w * .62f * (1 - (t - .34f) / .66f), a = d * 1.571f; var o = p + V3(Cos(a) * r, h * t, Sin(a) * r); s.Rod(o, o + V3(Cos(a) * w * .3f, w * .28f, Sin(a) * w * .3f), w * .07f, .004f, 3, c); }
        }
        /// <summary>A pointed window with light behind iron tracery. out points away from the wall.</summary>
        internal static void Lancet(Sculpt s, Vector3 p, Vector3 across, Vector3 away, float w, float h, float glow)
        {
            var up = V3(0, 1, 0); Vector3 o = p + away * .04f; var g = Glow(Ember, glow);
            s.Sheet(o - across * w * .5f, o + across * w * .5f, o + across * w * .5f + up * h * .62f, o - across * w * .5f + up * h * .62f, g); s.Sheet(o - across * w * .5f + up * h * .62f, o + across * w * .5f + up * h * .62f, o + up * h, o + up * h, g);
            Vector3 f = p + away * .1f; float t = w * .17f; for (int d = -1; d <= 1; d += 2) { s.Beam(f + across * (d * w * .56f), f + across * (d * w * .56f) + up * h * .63f, t, t, DarkStone); s.Beam(f + across * (d * w * .56f) + up * h * .62f, f + up * h * 1.06f, t, t, DarkStone); }
            s.Beam(f, f + up * h * .95f, t * .5f, t * .5f, Iron); s.Beam(f - across * w * .5f + up * h * .34f, f + across * w * .5f + up * h * .34f, t * .4f, t * .4f, Iron); s.Beam(f - across * w * .5f + up * h * .62f, f + across * w * .5f + up * h * .62f, t * .4f, t * .4f, Iron);
        }
        /// <summary>A flying buttress: half an arch from the hull up to the wall.</summary>
        internal static void Buttress(Sculpt s, Vector3 foot, Vector3 wall, float t, Color c)
        {
            Vector3 last = foot; for (int i = 1; i <= 5; i++) { float k = i / 5f; Vector3 p = V3(Mathf.Lerp(foot.x, wall.x, k * k), Mathf.Lerp(foot.y, wall.y, (float)Math.Sqrt(k)), Mathf.Lerp(foot.z, wall.z, k * k)); s.Beam(last, p, t, t * 1.3f, c); last = p; }
        }
        /// <summary>A dead branch that forks as it climbs: antlers, crowns, and what grows on old walkers.</summary>
        internal static void Branch(Sculpt s, Vector3 p, Vector3 dir, float len, float r, int forks, Color c)
        {
            Vector3 mid = p + dir * len * .5f + V3(s.R(-.1f, .1f), s.R(0, .16f), s.R(-.1f, .1f)) * len, end = p + dir * len + V3(s.R(-.12f, .12f), s.R(.02f, .22f), s.R(-.12f, .12f)) * len;
            s.Tube(new[] { p, mid, end }, new[] { r, r * .74f, forks > 0 ? r * .52f : .008f }, forks > 1 ? 6 : 4, c, c, .1f); if (forks <= 0) return;
            Vector3 d = (end - mid).normalized; for (int i = 0; i < 2; i++) Branch(s, i == 0 ? end : mid, (d + V3(s.R(-.75f, .75f), s.R(-.05f, .7f), s.R(-.7f, .7f))).normalized, len * s.R(.55f, .78f), r * (i == 0 ? .5f : .42f), forks - 1, c);
        }
        /// <summary>Roots gripping a hull from below.</summary>
        internal static void Roots(Sculpt s, float w, float top, float deep, float z0, float z1, int n, Color c)
        {
            for (int i = 0; i < n; i++)
            {
                float z = Mathf.Lerp(z0, z1, i / (n - 1f)); int d = i % 2 == 0 ? 1 : -1; var p = new Vector3[7]; var r = new float[7];
                for (int k = 0; k < 7; k++) { double a = Math.PI * (k / 6.0 * 1.12 - .06); p[k] = V3(d * Cos(a) * w * 1.04f, top - Sin(a) * deep * 1.05f, z + s.R(-.4f, .4f) + (k - 3) * .16f * d); r[k] = .2f * (1 - k / 9f); }
                s.Tube(p, r, 5, c, c, .16f);
            }
        }
        /// <summary>Runes cut thin into the timber.</summary>
        static void Runes(Sculpt s, float w, float y, float z0, float z1, int n)
        {
            for (int side = -1; side <= 1; side += 2) for (int i = 0; i < n; i++)
            {
                float z = Mathf.Lerp(z0, z1, i / (n - 1f)), x = side * w; var g = Glow(Rune, .8f); s.Beam(V3(x, y - .24f, z), V3(x, y + .24f, z), .05f, .035f, g);
                s.Beam(V3(x, y + (i % 3 - 1) * .14f, z), V3(x, y + (i % 3 - 1) * .14f + .15f, z + .16f), .05f, .03f, g); if (i % 2 == 0) s.Beam(V3(x, y - .1f, z), V3(x, y - .22f, z + .14f), .05f, .03f, g);
            }
        }

        // ---------------------------------------------------------------- bodies
        public static Sculpt WalkerBody(WalkerKind kind, Color banner)
        {
            var s = new Sculpt(7 + (int)kind) { Jitter = .1f }; switch (kind) { case WalkerKind.Rook: Raven(s, banner); break; case WalkerKind.Palfrey: Stag(s, banner); break; case WalkerKind.Steeple: Belfry(s, banner); break; case WalkerKind.Bastion: Keep(s, banner); break; case WalkerKind.Wyrmkeel: Longship(s, banner); break; default: Hall(s, banner); break; }
            var w = Walkers[(int)kind]; foreach (var m in w.Mounts) Socket(s, m, w.MountScale, w.Ledges && Math.Abs(m.x) > .1f ? Math.Sign(m.x) : 0); return s;
        }

        /// <summary>An empty weapon mount: an iron ring let into the deck, with a bracketed ledge under it when it hangs outboard.</summary>
        static void Socket(Sculpt s, Vector3 p, float k, int ledge)
        {
            if (ledge != 0) { s.Box(p - V3(0, .12f * k, 0), V3(1.7f * k, .2f * k, 1.9f * k), Timber); for (int e = -1; e <= 1; e += 2) s.Beam(p + V3(ledge * .7f * k, -.2f * k, e * .7f * k), p + V3(-ledge * .9f * k, -1.5f * k, e * .7f * k), .16f * k, .2f * k, TimberDark); }
            for (int i = 0; i < 10; i++) { float a = i * .6283f, b = a + .6283f; s.Beam(p + V3(Cos(a) * .52f * k, .05f * k, Sin(a) * .52f * k), p + V3(Cos(b) * .52f * k, .05f * k, Sin(b) * .52f * k), .14f * k, .12f * k, Iron); }
            for (int i = 0; i < 4; i++) { float a = i * 1.571f + .785f; s.Rod(p + V3(Cos(a) * .52f * k, 0, Sin(a) * .52f * k), p + V3(Cos(a) * .52f * k, .2f * k, Sin(a) * .52f * k), .08f * k, .06f * k, 5, Rust); }
        }

        static void Stag(Sculpt s, Color banner)
        {
            // an open cage of bent ribs under a narrow deck, with the rune-heart hung inside it
            Strakes(s, -4.4f, 3.7f, t => .35f + 1.15f * Sin(Math.PI * (.12 + t * .76)), t => .2f + .42f * Sin(Math.PI * t), t => .95f + .6f * (float)Math.Pow(Math.Abs(t * 2 - 1), 3), 10, 3, .09f, 0); Deck(s, -3.5f, 2.9f, t => .5f + .85f * Sin(Math.PI * (.12 + t * .76)), 1.02f, .36f);
            Vector3[] keel = { V3(0, .8f, -4.5f), V3(0, -.9f, -2.8f), V3(0, -1.4f, 0), V3(0, -.9f, 2.4f), V3(0, .5f, 3.8f) }; for (int i = 0; i < 4; i++) s.Beam(keel[i], keel[i + 1], .34f, .42f, TimberDark);
            for (int i = 0; i < 6; i++) { float t = i / 5f, z = -3.2f + t * 5.6f, w = 1.15f + .5f * Sin(Math.PI * (.15 + t * .75)), low = Mathf.Lerp(-.95f, -1.45f, Sin(Math.PI * t)); for (int d = -1; d <= 1; d += 2) { Vector3 a = V3(d * w, .85f, z), b = V3(d * w * 1.12f, 0, z + .08f), c = V3(d * w * .72f, low * .75f, z + .14f), e = V3(0, low, z + .18f); s.Beam(a, b, .2f, .24f, Timber); s.Beam(b, c, .19f, .22f, TimberGrey); s.Beam(c, e, .17f, .2f, Timber); s.Box(b, V3(.26f, .16f, .3f), Rust); } }
            s.Blob(V3(0, -.3f, .2f), V3(.4f, .46f, .5f), Glow(Rune, .8f), Glow(Rune, .95f), 6, 8, .12f); for (int i = 0; i < 6; i++) { float a = i * 1.047f; s.Beam(V3(Cos(a) * .55f, -.95f, .2f + Sin(a) * .6f), V3(Cos(a) * .55f, .4f, .2f + Sin(a) * .6f), .07f, .07f, Iron); }
            // a jointed neck of laminated beams, rope-strung front and back
            Vector3[] n = { V3(0, .7f, 3.1f), V3(0, 2f, 4.35f), V3(0, 3.3f, 4.95f), V3(0, 4.55f, 5.25f) }; for (int i = 0; i < 3; i++) { float w = .62f - i * .11f; for (int d = -1; d <= 1; d += 2) s.Beam(n[i] + V3(d * w * .36f, 0, 0), n[i + 1] + V3(d * w * .3f, 0, 0), w * .5f, w * 1.05f, d > 0 ? Timber : TimberGrey); s.Rod(n[i + 1] - V3(w * .75f, 0, 0), n[i + 1] + V3(w * .75f, 0, 0), w * .42f, w * .42f, 9, Rust); }
            Line(s, V3(0, 1.1f, 1.9f), V3(0, 4.9f, 4.9f), .25f, .045f); Line(s, V3(0, .3f, 3.9f), V3(0, 4.1f, 5.7f), -.15f, .045f); Tatter(s, V3(0, 1.9f, 3.7f), V3(0, 4.6f, 4.8f), 1.7f, V3(0, 0, -.6f), banner, 6);
            s.Tube(new[] { V3(0, 4.75f, 4.9f), V3(0, 4.9f, 5.8f), V3(0, 4.5f, 6.8f), V3(0, 3.95f, 7.8f), V3(0, 3.65f, 8.3f) }, new[] { .42f, .56f, .42f, .27f, .17f }, 8, Bone, Bone, .04f, .8f); s.Tube(new[] { V3(0, 4.25f, 5.6f), V3(0, 3.8f, 6.8f), V3(0, 3.35f, 7.9f) }, new[] { .32f, .23f, .12f }, 6, Bone, Bone, .05f, .8f);
            for (int d = -1; d <= 1; d += 2)
            {
                s.Blob(V3(d * .42f, 4.88f, 6.1f), V3(.12f, .17f, .22f), Char, Char, 4, 7, .05f); s.Blob(V3(d * .48f, 4.88f, 6.14f), V3(.05f, .07f, .09f), Glow(Rune), Glow(Rune), 4, 6, 0);
                Vector3 a = V3(d * .32f, 5.25f, 5.5f), b = V3(d * 1.4f, 6.3f, 4.9f), c = V3(d * 2.3f, 7.6f, 5.3f), e = V3(d * 2.2f, 8.8f, 6.2f); s.Tube(new[] { a, b, c, e }, new[] { .22f, .18f, .13f, .02f }, 7, TimberDark, TimberGrey, .08f); Branch(s, a + V3(d * .3f, .3f, -.1f), V3(d * .25f, .55f, .85f).normalized, 1.5f, .11f, 1, TimberGrey); Branch(s, b, V3(d * .2f, .95f, .4f).normalized, 1.6f, .11f, 1, TimberGrey); Branch(s, c, V3(d * .9f, .45f, .1f).normalized, 1.2f, .09f, 1, TimberGrey);
                Rail(s, .75f, 1.1f, V3(d * 1.3f, 1.05f, -.9f), V3(d * 1.35f, 1.05f, 1.2f)); Fan(s, V3(d * 1.35f, 1.2f, -.7f), new[] { V3(d * 3.4f, 5f, -2.2f), V3(d * 4.3f, 3.9f, -3.1f), V3(d * 4.5f, 2.5f, -3.7f), V3(d * 3.9f, 1.1f, -3.9f) }, V3(d * .25f, .1f, -.3f), .1f, banner, Canvas); Lamp(s, V3(d * .55f, 3.6f, 5.4f), .7f);
            }
        }

        static void Keep(Sculpt s, Color banner)
        {
            Strakes(s, -5.8f, 5.4f, t => 1.8f + .95f * Sin(Math.PI * t), t => 1.3f + .95f * Sin(Math.PI * t), t => 1.25f, 9, 5, .14f, 2); Deck(s, -5.6f, 5.3f, t => 1.75f + .95f * Sin(Math.PI * t), 1.3f, .5f);
            Vector3 c = V3(0, 1.35f, -1.6f);
            // a stone undercroft, then the town that grew on top of it, each storey wider than the last
            s.Box(c + V3(0, 1.35f, 0), V3(3.3f, 2.7f, 3.5f), DarkStone); for (int x = -1; x <= 1; x += 2) for (int z = -1; z <= 1; z += 2) for (int i = 0; i < 4; i++) s.Box(c + V3(x * 1.62f, .34f + i * .68f, z * 1.72f), V3(i % 2 == 0 ? .7f : .45f, .6f, i % 2 == 0 ? .45f : .7f), Stone);
            Lancet(s, c + V3(0, .1f, 1.78f), V3(1, 0, 0), V3(0, 0, 1), .9f, 2.2f, .9f); for (int d = -1; d <= 1; d += 2) Lancet(s, c + V3(d * 1.68f, .8f, 0), V3(0, 0, 1), V3(d, 0, 0), .55f, 1.5f, .8f);
            Storey(s, c + V3(0, 3f, 0), 2.15f, 2.2f, 2.3f, 3, 3, Plaster, .85f); Hip(s, c + V3(0, 5.25f, 0), 2.75f, 2.8f, 1.35f, 1.45f, 1.5f, 4, .7f); Storey(s, c + V3(0, 6.6f, 0), 1.35f, 1.45f, 1.9f, 2, 2, Timber, .85f); Roof(s, c + V3(0, 8.4f, 0), 1.75f, 1.9f, 4.3f, 9, .5f); for (int e = -1; e <= 1; e += 2) { s.Rod(c + V3(0, 12.6f, e * 1.85f), c + V3(0, 14.4f, e * 1.85f), .11f, .01f, 5, Iron); for (int d = -1; d <= 1; d += 2) Pinnacle(s, c + V3(d * 2.2f, 5.2f, e * 2.25f), .42f, 3.4f, DarkStone); }
            // a crooked watch-turret on one shoulder, chimneys on the other
            var w = c + V3(1.95f, 4.2f, 1.2f); s.Rod(w - V3(.4f, 1.6f, .3f), w, .1f, .8f, 7, TimberDark); s.Rod(w, w + V3(0, 3.4f, 0), .8f, .74f, 8, Timber); for (int i = 0; i < 3; i++) s.Rod(w + V3(0, .3f + i * 1.35f, 0), w + V3(0, .46f + i * 1.35f, 0), .86f, .86f, 8, Rust); for (int i = 0; i < 4; i++) { float a = i * 1.571f + .4f; s.Box(w + V3(Cos(a) * .74f, 2.3f, Sin(a) * .74f), V3(.26f, .6f, .26f), Glow(Ember, .8f)); } Hip(s, w + V3(0, 3.3f, 0), .98f, .98f, .02f, .02f, 5.2f, 10, .42f, V3(.15f, 0, -.2f));
            Chimney(s, c + V3(-1.7f, 4.6f, -1.2f), 5.6f, .42f); Chimney(s, c + V3(-1.95f, 4.6f, -.2f), 4.3f, .32f);
            // the yard-arm crane that lifts new weapons aboard
            var k = c + V3(-1.9f, 5.7f, 1.7f); s.Beam(k - V3(0, 2.6f, 0), k + V3(0, 1.6f, 0), .24f, .24f, TimberDark); s.Beam(k + V3(.5f, 1.1f, -.3f), k + V3(-2.1f, 1.9f, 1.4f), .2f, .24f, Timber); s.Beam(k, k + V3(-1.3f, 1.6f, .9f), .14f, .16f, TimberDark); Line(s, k + V3(-2f, 1.85f, 1.35f), k + V3(-2f, -.9f, 1.35f), 0, .035f, 2); s.Rod(k + V3(-2f, -1.3f, 1.35f), k + V3(-2f, -.9f, 1.35f), .05f, .16f, 6, Iron);
            for (int d = -1; d <= 1; d += 2)
            {
                for (int i = 0; i < 9; i++) { float z = -4.3f + i * .46f; s.Rod(V3(d * 2.72f, .7f, z), V3(d * 2.8f, 2.25f + s.R(-.2f, .2f), z), .2f, .16f, 6, Board(s), .06f); s.Rod(V3(d * 2.8f, 2.2f, z), V3(d * 2.8f, 2.75f, z), .17f, .02f, 6, TimberDark); } s.Beam(V3(d * 2.95f, 1.75f, -4.5f), V3(d * 2.95f, 1.75f, -.4f), .12f, .16f, Rust);
                Rail(s, .95f, .9f, V3(d * 2.35f, 1.35f, 2.6f), V3(d * 1.85f, 1.35f, 4.9f)); Lamp(s, c + V3(d * 1.9f, 3f, 2.3f), 1);
                s.Tube(new[] { V3(d * 1.5f, .3f, 5.2f), V3(d * 2.4f, .6f, 6f), V3(d * 2.6f, .2f, 7.1f), V3(d * 1.9f, .3f, 8.2f) }, new[] { .4f, .36f, .27f, .03f }, 7, Iron, Iron, .05f); s.Rod(V3(d * 2.1f, .5f, 5.7f), V3(d * 2.5f, .5f, 6.1f), .46f, .46f, 8, Rust);
            }
            for (int i = 0; i < 6; i++) { float x = -1.25f + i * .5f; s.Beam(V3(x, 1.4f, 5.5f), V3(x, -1.1f, 5.8f), .2f, .16f, i % 2 == 0 ? Timber : TimberGrey); s.Rod(V3(x, -1f, 5.8f), V3(x, -1.75f, 6f), .13f, .01f, 4, Iron); } for (int i = 0; i < 2; i++) s.Beam(V3(-1.6f, .7f - i * 1.1f, 5.75f), V3(1.6f, .7f - i * 1.1f, 5.75f), .16f, .22f, Rust);
            Tatter(s, c + V3(-1.5f, 5.1f, -2.95f), c + V3(1.5f, 5.1f, -2.95f), 4.6f, V3(0, 0, -.8f), banner, 6);
        }

        static void Belfry(Sculpt s, Color banner)
        {
            Strakes(s, -3.1f, 3.4f, t => 1.05f + .85f * Sin(Math.PI * t), t => 1f + 1.05f * Sin(Math.PI * t), t => 1.02f, 8, 5, .11f, 2); Deck(s, -2.9f, 3.3f, t => 1.05f + .8f * Sin(Math.PI * t), 1.06f, .36f);
            Vector3 c = V3(0, 1.1f, -1f);
            Storey(s, c, 1.12f, 1.12f, 2.8f, 2, 2, Timber, 0); Lancet(s, c + V3(0, .1f, 1.22f), V3(1, 0, 0), V3(0, 0, 1), .7f, 2.1f, .9f); for (int d = -1; d <= 1; d += 2) Lancet(s, c + V3(d * 1.22f, .7f, 0), V3(0, 0, 1), V3(d, 0, 0), .45f, 1.5f, .8f);
            // the gear loft, jettied out over the nave; its great wheel turns with the stride
            Storey(s, c + V3(0, 3.05f, 0), 1.5f, 1.5f, 2.3f, 2, 2, Plaster, 0); for (int d = -1; d <= 1; d += 2) { Lancet(s, c + V3(d * 1.62f, 3.35f, 0), V3(0, 0, 1), V3(d, 0, 0), .55f, 1.6f, .9f); for (int e = -1; e <= 1; e += 2) s.Beam(c + V3(d * 1.15f, 1.7f, e * 1.15f), c + V3(d * 1.6f, 3f, e * 1.6f), .16f, .18f, TimberDark); }
            // an open bell stage behind a gallery rail
            s.At(c + V3(0, 0, 0)); Deck(s, -1.85f, 1.85f, t => 1.85f, 5.55f, .42f); s.At(Vector3.zero); var g = c + V3(0, 5.6f, 0); Rail(s, .8f, .95f, g + V3(-1.75f, 0, -1.75f), g + V3(1.75f, 0, -1.75f), g + V3(1.75f, 0, 1.75f), g + V3(-1.75f, 0, 1.75f), g + V3(-1.75f, 0, -1.75f));
            for (int x = -1; x <= 1; x += 2) for (int z = -1; z <= 1; z += 2) { s.Beam(g + V3(x * 1.15f, 0, z * 1.15f), g + V3(x * 1.05f, 2.9f, z * 1.05f), .26f, .26f, Timber); s.Beam(g + V3(x * 1.1f, 1.8f, z * 1.1f), g + V3(x * .25f, 2.75f, z * 1.1f), .13f, .18f, TimberDark); s.Beam(g + V3(x * 1.1f, 1.8f, z * 1.1f), g + V3(x * 1.1f, 2.75f, z * .25f), .13f, .18f, TimberDark); Lamp(s, g + V3(x * 1.75f, 2.75f, z * 1.75f), .75f); }
            s.Beam(g + V3(-1.1f, 2.55f, 0), g + V3(1.1f, 2.55f, 0), .22f, .26f, TimberDark); s.Tube(new[] { g + V3(0, 2.4f, 0), g + V3(0, 2.2f, 0), g + V3(0, 1.4f, 0), g + V3(0, .85f, 0) }, new[] { .2f, .48f, .6f, .88f }, 12, Gold, Gold); s.Rod(g + V3(0, 1.1f, 0), g + V3(0, .55f, 0), .1f, .18f, 6, Iron);
            // a witch's hat of shingles, a little out of true
            Hip(s, g + V3(0, 2.8f, 0), 2.05f, 2.05f, 1.12f, 1.12f, 1.35f, 3, .5f); Hip(s, g + V3(0, 4.1f, 0), 1.16f, 1.16f, .03f, .03f, 6.4f, 12, .42f, V3(.22f, 0, -.4f)); var tip = g + V3(.22f, 10.4f, -.4f); s.Rod(tip, tip + V3(0, 1.3f, 0), .06f, .015f, 5, Iron); s.Sheet(tip + V3(0, .95f, .05f), tip + V3(0, .6f, .05f), tip + V3(0, .7f, -.9f), tip + V3(0, .95f, -1f), Gold);
            for (int d = -1; d <= 1; d += 2)
            {
                Fan(s, V3(d * 1.1f, 2.7f, -2.3f), new[] { V3(d * 3.1f, 7.4f, -3.6f), V3(d * 4.4f, 6f, -4.3f), V3(d * 4.9f, 4.1f, -4.8f), V3(d * 4.6f, 2.1f, -5f), V3(d * 3.5f, .3f, -4.7f) }, V3(d * .3f, .1f, -.4f), .12f, banner, Canvas);
                s.Blob(V3(d * .52f, 1.05f, 3.6f), V3(.13f, .12f, .16f), Glow(Rune), Glow(Rune), 4, 6, 0); Rail(s, .7f, .8f, V3(d * 1.55f, 1.1f, 1.9f), V3(d * 1.2f, 1.1f, 3.2f)); Line(s, g + V3(d * 1.8f, 2.7f, 1.8f), V3(d * 1.1f, 1.6f, 3.2f), .3f, .035f); Chimney(s, c + V3(d * 1.15f, 2.6f, -1.75f), d > 0 ? 4.6f : 3.9f, .24f);
            }
            // raven prow in riveted plate
            s.Tube(new[] { V3(0, .3f, 2.6f), V3(0, .8f, 3.5f), V3(0, .3f, 4.7f), V3(0, -.7f, 5.5f) }, new[] { .95f, .8f, .42f, .03f }, 8, Steel, Iron, .04f, 1.05f); s.Tube(new[] { V3(0, -.35f, 2.9f), V3(0, -.45f, 3.9f), V3(0, -.85f, 4.8f) }, new[] { .6f, .4f, .03f }, 7, Rust, Rust, .05f); s.Tube(new[] { V3(0, .55f, 3.05f), V3(0, .6f, 3.25f) }, new[] { .98f, .98f }, 8, Gold, Gold, 0, 1.05f);
        }
    }
}
