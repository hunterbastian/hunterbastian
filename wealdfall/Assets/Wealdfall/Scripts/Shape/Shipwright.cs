using System;
using UnityEngine;
using static Wealdfall.Sculpt;

namespace Wealdfall
{
    /// <summary>A wheel that turns while the walker walks: a toothed drive gear, or a windmill of canvas.</summary>
    public struct WheelSpec
    {
        public Vector3 At; public float R, Rate; public bool Sail, Facing;
        public WheelSpec(float x, float y, float z, float r, float rate = 1, bool sail = false, bool facing = false) { At = new Vector3(x, y, z); R = r; Rate = rate; Sail = sail; Facing = facing; }
        /// <summary>How the wheel sits after turning by some degrees.</summary>
        public Quaternion Turn(float deg) => Sail ? Quaternion.Euler(0, 0, deg) : Facing ? Quaternion.Euler(0, 90, 0) * Quaternion.Euler(deg, 0, 0) : Quaternion.Euler(deg, 0, 0);
    }

    /// <summary>The shipwright's kit: real boards, frames, shingles, canvas and gearing that the walkers are put together from.</summary>
    public static partial class Models
    {
        internal static readonly Color Timber = new Color(.345f, .28f, .215f), TimberGrey = new Color(.385f, .36f, .32f), TimberDark = new Color(.215f, .17f, .135f), Fresh = new Color(.47f, .38f, .27f),
            Canvas = new Color(.60f, .535f, .41f), Plaster = new Color(.39f, .365f, .32f), Rope = new Color(.44f, .355f, .23f), Shingle = new Color(.17f, .175f, .185f), ShingleOld = new Color(.255f, .24f, .22f);

        /// <summary>Boards come from many trees, and a few are new repairs.</summary>
        static Color Board(Sculpt s) { float r = s.R(0, 1); return r < .40f ? Timber : r < .76f ? TimberGrey : r < .95f ? TimberDark : Fresh; }

        /// <summary>A clinker-built hull: every strake is a run of separate boards over bent frames, with a dark lining behind the gaps.</summary>
        static void Strakes(Sculpt s, float z0, float z1, Func<float, float> width, Func<float, float> depth, Func<float, float> top, int sections, int rows, float thick, int ribEvery)
        {
            s.Hull(z0, z1, t => width(t) * .93f, t => depth(t) * .93f, t => top(t) - thick, Char, Char, sections, 6);
            Vector3 P(float t, double a, float grow) => V3((float)Math.Cos(a) * (width(t) + grow), top(t) - (float)Math.Pow(Math.Sin(a), .8) * (depth(t) + grow), Mathf.Lerp(z0, z1, t));
            for (int d = -1; d <= 1; d += 2)
            {
                for (int k = 0; k < rows; k++)
                {
                    double a0 = Math.PI * .5 * k / rows, a1 = Math.PI * .5 * (k + 1) / rows, am = (a0 + a1) / 2; Color c = Board(s); int left = 0;
                    for (int i = 0; i < sections; i++)
                    {
                        if (left-- <= 0) { c = Board(s); left = (int)s.R(1, 4); }
                        float t0 = i / (float)sections, t1 = (i + 1f) / sections, tm = (t0 + t1) / 2; Vector3 p = P(t0, am, 0), q = P(t1, am, 0), wide = P(tm, a1, 0) - P(tm, a0, 0), run = q - p; if (d < 0) { p.x = -p.x; q.x = -q.x; wide.x = -wide.x; run.x = -run.x; }
                        Vector3 n = Vector3.Cross(run, wide).normalized; Vector3 m = (p + q) / 2; if (n.x * d < 0 || Math.Abs(n.x) < .02f && n.y > 0) n = -n;
                        s.Box(m + n * thick * .3f, V3(wide.magnitude * 1.1f, thick, run.magnitude * 1.015f), Quaternion.LookRotation(run, (n - wide.normalized * .12f).normalized), c);
                    }
                }
                for (int i = ribEvery / 2; i <= sections && ribEvery > 0; i += ribEvery)
                {
                    float t = i / (float)sections; if (width(t) < thick * 3) continue; Vector3 last = P(t, 0, thick * 1.5f); last.y += thick * 3; last.x *= d;
                    for (int k = 0; k <= 5; k++) { Vector3 p = P(t, Math.PI * .5 * k / 5, thick * 1.6f); p.x *= d; s.Beam(last, p, thick * 1.7f, thick * 1.7f, TimberDark); last = p; }
                }
                for (int i = 0; i < sections; i++) { Vector3 p = P(i / (float)sections, 0, thick), q = P((i + 1f) / sections, 0, thick); p.x *= d; q.x *= d; s.Beam(p, q, thick * 2.6f, thick * 2f, i % 3 == 0 ? TimberGrey : Timber); }
            }
            for (int i = 0; i < sections; i++) s.Beam(P(i / (float)sections, Math.PI / 2, thick), P((i + 1f) / sections, Math.PI / 2, thick), thick * 2.6f, thick * 3.4f, TimberDark);
        }
        /// <summary>Deck boards laid across the beam, none of them quite the same length.</summary>
        static void Deck(Sculpt s, float z0, float z1, Func<float, float> half, float y, float pitch)
        {
            int n = Math.Max(1, (int)((z1 - z0) / pitch)); for (int i = 0; i < n; i++) { float t = (i + .5f) / n, w = half(t); if (w > .1f) s.Box(V3(s.R(-.04f, .04f) * w, y + s.R(-.05f, .05f) * pitch, Mathf.Lerp(z0, z1, t)), V3(w * 2 * s.R(.95f, 1.05f), pitch * .28f, (z1 - z0) / n * .93f), Board(s)); }
        }
        /// <summary>Posts and two rails along a path.</summary>
        static void Rail(Sculpt s, float h, float step, params Vector3[] path)
        {
            var up = V3(0, 1, 0); float t = h * .09f;
            for (int i = 0; i + 1 < path.Length; i++) { Vector3 a = path[i], b = path[i + 1]; int n = Math.Max(1, (int)Math.Round((b - a).magnitude / step)); for (int k = 0; k <= n; k++) { var p = Vector3.Lerp(a, b, k / (float)n); s.Beam(p, p + up * h * s.R(.98f, 1.12f), t * 1.3f, t * 1.3f, TimberDark); } s.Beam(a + up * h * .95f, b + up * h * .95f, t * 1.4f, t, Timber); s.Beam(a + up * h * .5f, b + up * h * .5f, t, t, TimberGrey); }
        }
        /// <summary>Two chords and a zigzag between them.</summary>
        static void Truss(Sculpt s, Vector3 a, Vector3 b, Vector3 side, float w0, float w1, float t, int bays, Color c)
        {
            s.Beam(a + side * w0, b + side * w1, t, t, c); s.Beam(a - side * w0, b - side * w1, t, t, c);
            for (int i = 0; i < bays; i++) { float u = i / (float)bays, v = (i + 1f) / bays; int d = i % 2 == 0 ? 1 : -1; s.Beam(Vector3.Lerp(a, b, u) + side * (d * Mathf.Lerp(w0, w1, u)), Vector3.Lerp(a, b, v) - side * (d * Mathf.Lerp(w0, w1, v)), t * .6f, t * .6f, TimberDark); }
        }
        static void Line(Sculpt s, Vector3 a, Vector3 b, float sag, float r, int parts = 5)
        {
            Vector3 last = a; for (int i = 1; i <= parts; i++) { float t = i / (float)parts; Vector3 p = Vector3.Lerp(a, b, t) - V3(0, sag * 4 * t * (1 - t), 0); s.Beam(last, p, r * 2, r * 2, Rope); last = p; }
        }
        /// <summary>Overlapping shingles on a sloped quad: a-b is the eave, d-c the ridge.</summary>
        static void Shingles(Sculpt s, Vector3 a, Vector3 b, Vector3 c, Vector3 d, int courses, float wide, float thick)
        {
            Vector3 n = Vector3.Cross(b - a, d - a).normalized; if (n.y < 0) n = -n; s.Sheet(a, b, c, d, Char);
            for (int i = 0; i < courses; i++)
            {
                float t0 = i / (float)courses, t1 = (i + 1f) / courses; Vector3 A = Vector3.Lerp(a, d, t0), B = Vector3.Lerp(b, c, t0), A1 = Vector3.Lerp(a, d, t1), B1 = Vector3.Lerp(b, c, t1); float len = ((B - A).magnitude + (B1 - A1).magnitude) / 2; int m = Math.Max(1, (int)Math.Round(len / wide));
                for (int j = 0; j < m; j++) { float u = (j + .5f) / m; Vector3 p0 = Vector3.Lerp(A, B, u) + n * thick * 1.7f, p1 = Vector3.Lerp(A1, B1, u) + n * thick * .5f, run = p1 - p0; p0 -= run * s.R(.02f, .22f); run = p1 - p0; s.Box((p0 + p1) / 2, V3(len / m * .97f, thick, run.magnitude * 1.06f), Quaternion.LookRotation(run, n), s.R(0, 1) < .68f ? Shingle : ShingleOld); }
            }
        }
        /// <summary>One face of a framed wall: fill, studs, plates, braces, and lamplit windows in every other bay.</summary>
        static void Wall(Sculpt s, Vector3 a, Vector3 b, float h, Vector3 away, int bays, Color fill, float light, int phase)
        {
            var up = V3(0, 1, 0); float t = h * .075f, bay = (b - a).magnitude / bays; Vector3 on = (b - a).normalized;
            if (fill.r == Plaster.r) s.Box((a + b) / 2 + up * h / 2, V3((b - a).magnitude, h, t * .6f), Quaternion.LookRotation(away, up), fill);
            else { s.Box((a + b) / 2 + up * h / 2, V3((b - a).magnitude, h, t * .4f), Quaternion.LookRotation(away, up), Char); int n = Math.Max(3, bays * 3); for (int i = 0; i < n; i++) s.Box(Vector3.Lerp(a, b, (i + .5f) / n) + up * h * s.R(.485f, .515f) + away * t * .3f, V3((b - a).magnitude / n * .93f, h, t * .5f), Quaternion.LookRotation(away, up), Board(s)); }
            for (int i = 0; i <= bays; i++) { var p = Vector3.Lerp(a, b, i / (float)bays) + away * t * .5f; s.Beam(p, p + up * h, t * 1.5f, t * 1.5f, TimberDark); }
            s.Beam(a + away * t * .6f, b + away * t * .6f, t * 1.7f, t * 1.7f, TimberDark); s.Beam(a + up * h + away * t * .6f, b + up * h + away * t * .6f, t * 1.7f, t * 1.7f, TimberDark);
            for (int i = 0; i < bays; i++)
            {
                Vector3 m = Vector3.Lerp(a, b, (i + .5f) / bays) + away * t * .5f;
                if (light > 0 && (i + phase) % 2 == 0) { float w = bay * .24f; var q = m + up * h * .55f; w *= .72f; s.Box(q, V3(w * 2, h * .4f, t * .5f), Quaternion.LookRotation(away, up), Glow(Ember, light)); s.Sheet(q - on * w + up * h * .2f + away * t * .25f, q + on * w + up * h * .2f + away * t * .25f, q + up * h * .36f + away * t * .25f, q + up * h * .36f + away * t * .25f, Glow(Ember, light)); for (int e = -1; e <= 1; e += 2) { s.Beam(q + on * (e * w * 1.2f) - up * h * .22f + away * t * .2f, q + on * (e * w * 1.2f) + up * h * .2f + away * t * .2f, t * .8f, t * .8f, TimberDark); s.Beam(q + on * (e * w * 1.2f) + up * h * .19f + away * t * .2f, q + up * h * .4f + away * t * .2f, t * .8f, t * .8f, TimberDark); } s.Beam(q - on * w * 1.3f - up * h * .22f + away * t * .3f, q + on * w * 1.3f - up * h * .22f + away * t * .3f, t * 1.4f, t, TimberDark); s.Beam(q - up * h * .2f + away * t * .3f, q + up * h * .2f + away * t * .3f, t * .5f, t * .5f, Iron); s.Beam(q - on * w + away * t * .3f, q + on * w + away * t * .3f, t * .5f, t * .5f, Iron); }
                else { int d = i * 2 < bays ? 1 : -1; s.Beam(m - on * (d * bay * .42f) + up * h * .06f, m + on * (d * bay * .42f) + up * h * .94f, t, t, TimberDark); }
            }
        }
        /// <summary>A framed storey, jettied out on beam ends.</summary>
        static void Storey(Sculpt s, Vector3 c, float w, float l, float h, int nx, int nz, Color fill, float light)
        {
            Wall(s, c + V3(-w, 0, l), c + V3(w, 0, l), h, V3(0, 0, 1), nx, fill, light, nx % 2 == 1 ? 1 : 0); Wall(s, c + V3(w, 0, -l), c + V3(-w, 0, -l), h, V3(0, 0, -1), nx, fill, light, 1); Wall(s, c + V3(w, 0, l), c + V3(w, 0, -l), h, V3(1, 0, 0), nz, fill, light, 0); Wall(s, c + V3(-w, 0, -l), c + V3(-w, 0, l), h, V3(-1, 0, 0), nz, fill, light, 1);
            float t = h * .1f; for (int i = 0; i <= nx + 1; i++) { float x = Mathf.Lerp(-w, w, i / (nx + 1f)); s.Beam(c + V3(x, -t * .7f, -l - t * 1.8f), c + V3(x, -t * .7f, l + t * 1.8f), t, t * 1.1f, Timber); }
        }
        /// <summary>A steep shingled gable along Z over a rectangle, with bargeboards and gable walls.</summary>
        static void Roof(Sculpt s, Vector3 c, float w, float l, float h, int courses, float wide)
        {
            float t = h * .035f; for (int d = -1; d <= 1; d += 2) { Shingles(s, c + V3(d * w, 0, -l), c + V3(d * w, 0, l), c + V3(0, h, l), c + V3(0, h, -l), courses, wide, t); for (int e = -1; e <= 1; e += 2) s.Beam(c + V3(d * w * 1.05f, -h * .05f, e * l * 1.02f), c + V3(-d * w * .12f, h * 1.12f, e * l * 1.02f), t * 1.4f, t * 2.6f, TimberDark); }
            for (int e = -1; e <= 1; e += 2) { s.Sheet(c + V3(-w * .92f, 0, e * l * .88f), c + V3(w * .92f, 0, e * l * .88f), c + V3(0, h * .95f, e * l * .88f), c + V3(0, h * .95f, e * l * .88f), TimberDark); s.Beam(c + V3(0, 0, e * l * .9f), c + V3(0, h, e * l * .9f), t * 1.6f, t * 1.6f, Timber); Lancet(s, c + V3(0, h * .14f, e * l * .9f), V3(1, 0, 0), V3(0, 0, e), w * .34f, h * .38f, .8f); }
            s.Beam(c + V3(0, h * 1.02f, -l * 1.02f), c + V3(0, h * 1.02f, l * 1.02f), t * 2.4f, t * 2, TimberDark);
        }
        /// <summary>Four shingled faces between two squares or rectangles. Lean moves the top.</summary>
        static void Hip(Sculpt s, Vector3 c, float w0, float l0, float w1, float l1, float h, int courses, float wide, Vector3 lean = default)
        {
            Vector3 A(int i) => c + V3(i == 0 || i == 3 ? -w0 : w0, 0, i < 2 ? -l0 : l0); Vector3 B(int i) => c + lean + V3(i == 0 || i == 3 ? -w1 : w1, h, i < 2 ? -l1 : l1); float t = Math.Min(.35f, h * .03f + .02f);
            for (int i = 0; i < 4; i++) { int j = (i + 1) % 4; Shingles(s, A(i), A(j), B(j), B(i), courses, wide, t); s.Beam(A(i), B(i), t * 2, t * 2, TimberDark); }
        }
        /// <summary>A stone stack with iron bands and embers at the lip.</summary>
        static void Chimney(Sculpt s, Vector3 p, float h, float r)
        {
            s.Rod(p, p + V3(0, h, 0), r, r * .78f, 7, DarkStone, .06f); for (int i = 1; i <= 2; i++) s.Rod(p + V3(0, h * i * .33f, 0), p + V3(0, h * i * .33f + r * .3f, 0), r * 1.06f, r * 1.06f, 7, Rust); s.Rod(p + V3(0, h, 0), p + V3(0, h + r * .5f, 0), r * 1.1f, r * 1.15f, 7, Stone, .05f); s.Rod(p + V3(0, h + r * .5f, 0), p + V3(0, h + r * .56f, 0), r * .75f, r * .7f, 7, Glow(Ember, .7f));
        }
        static void Lamp(Sculpt s, Vector3 hook, float k) { s.Beam(hook, hook - V3(0, .5f * k, 0), .05f * k, .05f * k, Iron); s.Rod(hook - V3(0, .95f * k, 0), hook - V3(0, .55f * k, 0), .15f * k, .17f * k, 6, Glow(Ember)); s.Rod(hook - V3(0, .55f * k, 0), hook - V3(0, .38f * k, 0), .24f * k, .03f * k, 6, Iron); s.Rod(hook - V3(0, 1.02f * k, 0), hook - V3(0, .94f * k, 0), .2f * k, .2f * k, 6, Iron); }

        /// <summary>A folding wing of canvas stretched between spars, patched and frayed at the trailing edge.</summary>
        static void Fan(Sculpt s, Vector3 root, Vector3[] tips, Vector3 belly, float r, Color a, Color b)
        {
            const int rows = 5; int n = tips.Length; Vector3 P(int i, float t) => Vector3.Lerp(root, tips[i], t) + V3(0, (float)Math.Sin(Math.PI * t) * (tips[i] - root).magnitude * .07f, 0); Vector3 M(int i, float t) => (P(i, t) + P(i + 1, t)) / 2 * (1 - .07f * t * t) + root * (.07f * t * t) + belly * t;
            for (int i = 0; i < n; i++) { s.Tube(new[] { P(i, 0), P(i, .33f), P(i, .67f), P(i, 1.04f) }, new[] { r, r * .8f, r * .6f, r * .25f }, 5, Timber, TimberDark, .05f); }
            for (int i = 0; i + 1 < n; i++) for (int k = 0; k < rows; k++)
            {
                float t0 = Mathf.Lerp(.14f, .98f, k / (float)rows), t1 = Mathf.Lerp(.14f, .98f, (k + 1f) / rows); Color c = i % 2 == 0 ? a : b; if (s.R(0, 1) < .1f) c = s.R(0, 1) < .5f ? Rag : Canvas;
                if (k < rows - 1 || s.R(0, 1) > .12f) s.Sheet(P(i, t0), M(i, t0), M(i, t1), P(i, t1), c); if (k < rows - 1 || s.R(0, 1) > .12f) s.Sheet(M(i, t0), P(i + 1, t0), P(i + 1, t1), M(i, t1), c);
                if (k % 2 == 1) { s.Beam(P(i, t1), M(i, t1), r * .5f, r * .5f, TimberGrey); s.Beam(M(i, t1), P(i + 1, t1), r * .5f, r * .5f, TimberGrey); }
            }
        }
        /// <summary>A battened square sail filled by a wind along blow, striped and patched.</summary>
        static void SquareSail(Sculpt s, Vector3 l, Vector3 r, float drop, Vector3 blow, int cols, int rows, Color a, Color b, float spar)
        {
            Vector3 P(int i, int k) { float u = i / (float)cols, v = k / (float)rows; return Vector3.Lerp(l, r, .04f + u * .92f) - V3(0, drop * v * (1 + .06f * (float)Math.Sin(u * 9)), 0) + blow * ((float)Math.Sin(Math.PI * (.08 + u * .84)) * (float)Math.Sin(Math.PI * Math.Min(1, v * .72 + .04))); }
            for (int i = 0; i < cols; i++) for (int k = 0; k < rows; k++) { if (k == rows - 1 && s.R(0, 1) < .25f || s.R(0, 1) < .02f) continue; Color c = i % 4 < 2 ? a : b; if (s.R(0, 1) < .04f) c = Rag; s.Sheet(P(i, k), P(i + 1, k), P(i + 1, k + 1), P(i, k + 1), c); }
            for (int k = 2; k < rows; k += 2) for (int i = 0; i < cols; i++) s.Beam(P(i, k), P(i + 1, k), spar * .35f, spar * .35f, TimberGrey);
            s.Tube(new[] { l, (l + r) / 2 + V3(0, spar, 0), r }, new[] { spar * .6f, spar, spar * .6f }, 6, Timber, Timber); Line(s, P(0, rows - 1), P(0, 0) - blow, 0, spar * .15f, 3); Line(s, P(cols, rows - 1), P(cols, 0) - blow, 0, spar * .15f, 3);
        }

        /// <summary>A wooden drive gear turning about X.</summary>
        public static Sculpt Gear(float r)
        {
            var s = new Sculpt(31) { Jitter = .12f }; int n = r > 1.6f ? 20 : 14; Vector3 At(float a, float q) => V3(0, Sin(a) * q, Cos(a) * q); float step = (float)Math.PI * 2 / n;
            for (int i = 0; i < n; i++) { float a = i * step; s.Beam(At(a, r * .84f), At(a + step, r * .84f), r * .22f, r * .2f, i % 3 == 0 ? TimberGrey : Timber); s.Beam(At(a, r * .88f), At(a, r * 1.08f), r * .2f, r * .13f, TimberDark); s.Beam(At(a, r * .72f), At(a + step, r * .72f), r * .27f, r * .05f, Rust); }
            for (int i = 0; i < 6; i++) { float a = i * 1.0472f; s.Beam(At(a, 0), At(a, r * .82f), r * .13f, r * .14f, i % 2 == 0 ? Timber : TimberGrey); }
            s.Rod(V3(-r * .24f, 0, 0), V3(r * .24f, 0, 0), r * .24f, r * .24f, 9, Iron); s.Rod(V3(-r * .34f, 0, 0), V3(r * .34f, 0, 0), r * .1f, r * .1f, 7, Rust); return s;
        }
        /// <summary>A windmill of canvas blades turning about Z.</summary>
        public static Sculpt Rotor(float r, Color banner)
        {
            var s = new Sculpt(32) { Jitter = .1f };
            for (int i = 0; i < 6; i++)
            {
                float a = i * 1.0472f; Vector3 o = V3(Cos(a), Sin(a), 0), p = V3(-Sin(a), Cos(a), 0), back = V3(0, 0, r * .1f); s.Rod(V3(0, 0, 0), o * r, r * .035f, r * .018f, 5, Timber); const int k = 5; Color c = i % 2 == 0 ? banner : Canvas;
                for (int j = 0; j < k; j++) { float q0 = r * (.2f + j * .155f), q1 = r * (.2f + (j + 1) * .155f), w0 = r * (.2f + j * .035f), w1 = r * (.2f + (j + 1) * .035f); s.Sheet(o * q0, o * q1, o * q1 + p * w1 + back, o * q0 + p * w0 + back, s.R(0, 1) < .12f ? Rag : c); s.Beam(o * q1, o * q1 + p * w1 + back, r * .018f, r * .018f, TimberGrey); }
                s.Beam(o * r * .2f + p * r * .2f + back, o * r * .975f + p * r * .375f + back, r * .018f, r * .018f, TimberGrey);
            }
            s.Rod(V3(0, 0, -r * .12f), V3(0, 0, r * .2f), r * .1f, r * .1f, 8, Iron); s.Rod(V3(0, 0, -r * .28f), V3(0, 0, -r * .1f), .01f, r * .08f, 8, Rust); return s;
        }

        // ---------------------------------------------------------------- limbs
        /// <summary>Leg bones are built along +Z from joint to joint so inverse kinematics can simply aim them. +Y faces the way the knee bends.</summary>
        public static Sculpt WoodBone(float len, float r, bool lower)
        {
            var s = new Sculpt(lower ? 5 : 4) { Jitter = .12f };
            void Drum(float z, float q, float half, int teeth) { s.Rod(V3(-half, 0, z), V3(half, 0, z), q, q, 12, TimberDark); for (int d = -1; d <= 1; d += 2) { s.Rod(V3(d * half * .82f, 0, z), V3(d * half * 1.06f, 0, z), q * 1.1f, q * 1.1f, 12, Rust); s.Rod(V3(d * half * .9f, 0, z), V3(d * half * 1.3f, 0, z), q * .38f, q * .3f, 8, Iron); for (int i = 0; i < teeth; i++) { float a = i * 6.2832f / teeth; s.Beam(V3(d * half * .94f, Sin(a) * q, z + Cos(a) * q), V3(d * half * .94f, Sin(a) * q * 1.3f, z + Cos(a) * q * 1.3f), half * .24f, q * .22f, TimberDark); } } }
            if (!lower)
            {
                Drum(0, r * 1.25f, r * 1.05f, 12);
                for (int d = -1; d <= 1; d += 2)
                {
                    // paired cheeks of laminated timber with a lattice between their edges
                    Vector3 a = V3(d * r * .7f, 0, 0), b = V3(d * r * .55f, 0, len); Truss(s, a, b, V3(0, 1, 0), r * .82f, r * .5f, r * .36f, 4, d > 0 ? Timber : TimberGrey); s.Beam(a + V3(0, 0, len * .12f), b - V3(0, 0, len * .1f), r * .16f, r * .55f, TimberDark);
                }
                for (int i = 1; i < 5; i++) { float t = i / 5f, y = Mathf.Lerp(.82f, .5f, t) * r; for (int e = -1; e <= 1; e += 2) s.Rod(V3(-r * .95f, e * y, len * t), V3(r * .95f, e * y, len * t), r * .13f, r * .13f, 6, Iron); }
                for (int d = -1; d <= 1; d += 2) { s.Rod(V3(d * r * .22f, r * 1.2f, 0), V3(d * r * .22f, r * .95f, len), r * .07f, r * .07f, 5, Rope); s.Rod(V3(d * r * .22f, -r * 1.2f, 0), V3(d * r * .22f, -r * .85f, len), r * .07f, r * .07f, 5, Rope); }
                s.Rod(V3(0, 0, len * .14f), V3(0, 0, len * .8f), r * .16f, r * .13f, 6, Glow(Rune, .4f));
            }
            else
            {
                Drum(0, r * .98f, r * .9f, 10);
                for (int i = 0; i < 4; i++) { float z0 = len * (.06f + i * .235f), z1 = len * (.06f + (i + 1) * .235f), w = r * Mathf.Lerp(1.1f, .62f, i / 3f); s.Beam(V3(0, 0, z0), V3(0, 0, z1), w, w * 1.15f, i % 2 == 0 ? Timber : TimberGrey); s.Box(V3(0, 0, z1), V3(w * 1.12f, w * 1.28f, r * .22f), Rust); }
                for (int d = -1; d <= 1; d += 2) { s.Beam(V3(d * r * .85f, 0, 0), V3(d * r * .38f, 0, len * .8f), r * .3f, r * .5f, d > 0 ? TimberGrey : TimberDark); s.Box(V3(d * r * .3f, r * .85f, len * .3f), V3(r * .56f, r * .16f, len * .42f), Quaternion.Euler(3, 0, d * -12), d > 0 ? Timber : Fresh, .9f); }
                s.Box(V3(0, r * 1f, len * .16f), V3(r * 1.35f, r * .12f, r * .3f), Iron); s.Box(V3(0, r * .92f, len * .44f), V3(r * 1.25f, r * .12f, r * .3f), Iron);
                s.Rod(V3(0, -r * 1.15f, len * .02f), V3(0, -r * .95f, len * .36f), r * .26f, r * .26f, 7, Iron); s.Rod(V3(0, -r * .95f, len * .34f), V3(0, -r * .4f, len * .84f), r * .12f, r * .12f, 6, Steel); // the ram that straightens the knee
                for (int i = 0; i < 4; i++) s.Box(V3(0, 0, len * (.87f + i * .022f)), V3(r * .86f, r * .92f, len * .016f), Rope); s.Rod(V3(-r * .55f, 0, len), V3(r * .55f, 0, len), r * .42f, r * .42f, 8, Iron);
            }
            return s;
        }
        /// <summary>Splayed timber toes on a sprung ankle, shod in iron.</summary>
        public static Sculpt WoodFoot(float r)
        {
            var s = new Sculpt(6) { Jitter = .12f }; s.Rod(V3(0, r * 1.7f, 0), V3(0, r * .5f, 0), r * .55f, r * .95f, 8, TimberDark); s.Rod(V3(0, r * .2f, 0), V3(0, r * .75f, 0), r * 1.35f, r * 1.15f, 9, Timber); s.Rod(V3(0, r * .5f, 0), V3(0, r * .72f, 0), r * 1.36f, r * 1.3f, 9, Rust);
            for (int i = 0; i < 4; i++)
            {
                var q = Quaternion.Euler(0, i == 3 ? 180 : (i - 1) * 42, 0); float l = i == 3 ? .62f : 1; Vector3 a = q * V3(0, r * .75f, r * .6f), b = q * V3(0, r * .85f, r * 2f * l), c = q * V3(0, r * .22f, r * 3.5f * l); s.Beam(a, b, r * .78f, r * .42f, Timber); s.Beam(b, c, r * .64f, r * .36f, TimberGrey); s.Rod(b - q * V3(r * .5f, 0, 0), b + q * V3(r * .5f, 0, 0), r * .26f, r * .26f, 7, Iron); s.Rod(q * V3(0, r * .26f, r * 3.2f * l), q * V3(0, -r * .08f, r * 4.2f * l), r * .36f, r * .06f, 5, Iron);
                s.Beam(q * V3(0, r * 1.5f, r * .4f), b + V3(0, r * .15f, 0), r * .16f, r * .1f, Steel);
            }
            return s;
        }
    }
}
