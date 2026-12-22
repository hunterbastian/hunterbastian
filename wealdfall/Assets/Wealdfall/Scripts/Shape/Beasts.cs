using System;
using UnityEngine;
using static Wealdfall.Sculpt;

namespace Wealdfall
{
    public enum BeastShape { Theropod, Sauropod, Horned }

    /// <summary>
    /// Proportions, look and temperament of a dinosaur-shaped foe. The three giants are old animals the
    /// kingdom could never move; runners are the same frame at a tenth the size.
    /// </summary>
    public sealed class BeastSpec
    {
        public string Name, Title; public BeastShape Shape; public float Hip, Length, Girth, Head, Speed, Hp, Damage, Scale = 1, Radius;
        public int NeckSegs, TailSegs; public float NeckLen, TailLen, NeckPitch; public Vector3 NeckRoot, TailRoot; public Color Hide, Belly, Eye; public LegSpec[] Legs; public string Size; public int Level, Tithe; public string Dress = "";
    }

    public static class Beasts
    {
        static Vector3 v(float x, float y, float z) => new Vector3(x, y, z);

        public static readonly BeastSpec[] Giants =
        {
            new BeastSpec
            {
                Name = "Vharn", Title = "Vharn, the Gate-Eater", Shape = BeastShape.Theropod, Hip = 12, Length = 9, Girth = 3.7f, Head = 5.4f, Size = "Large", Scale = 1.4f, Speed = 13, Hp = 6800, Damage = 88, Radius = 7.5f, Level = 8, Tithe = 2600, Dress = "spines",
                NeckSegs = 3, NeckLen = 5.4f, NeckPitch = -34, NeckRoot = v(0, 1.5f, 6.4f), TailSegs = 8, TailLen = 17, TailRoot = v(0, .9f, -5.4f),
                Hide = new Color(.27f, .235f, .19f), Belly = new Color(.34f, .29f, .23f), Eye = Models.Baleful,
                Legs = new[]
                {
                    new LegSpec(v(2.7f, .1f, -1), v(3.3f, 0, .6f), v(.1f, 0, 1), 6.2f, 6.2f, 3.4f, 1.5f, 0),
                    new LegSpec(v(-2.7f, .1f, -1), v(-3.3f, 0, .6f), v(-.1f, 0, 1), 6.2f, 6.2f, 3.4f, 1.5f, 1),
                }
            },
            new BeastSpec
            {
                Name = "Ossuar", Title = "Ossuar, the Long Mourner", Shape = BeastShape.Sauropod, Hip = 13.5f, Length = 15, Girth = 5.8f, Head = 2.9f, Size = "Mega", Scale = 1.8f, Speed = 9, Hp = 14000, Damage = 120, Radius = 15, Level = 12, Tithe = 6000, Dress = "sail",
                NeckSegs = 9, NeckLen = 23, NeckPitch = -36, NeckRoot = v(0, 2.6f, 9.4f), TailSegs = 10, TailLen = 25, TailRoot = v(0, 1.2f, -9.6f),
                Hide = new Color(.30f, .315f, .30f), Belly = new Color(.36f, .355f, .31f), Eye = Models.Rune,
                Legs = new[]
                {
                    new LegSpec(v(4.2f, -.5f, 6.5f), v(5f, 0, 7), v(.2f, 0, -1), 7.4f, 7.4f, 0, 2f, 0), new LegSpec(v(-4.2f, -.5f, 6.5f), v(-5f, 0, 7), v(-.2f, 0, -1), 7.4f, 7.4f, 0, 2f, 1),
                    new LegSpec(v(4.4f, -.5f, -6.5f), v(5.2f, 0, -6.6f), v(.2f, 0, 1), 7.4f, 7.4f, 0, 2.2f, 2), new LegSpec(v(-4.4f, -.5f, -6.5f), v(-5.2f, 0, -6.6f), v(-.2f, 0, 1), 7.4f, 7.4f, 0, 2.2f, 3),
                }
            },
            new BeastSpec
            {
                Name = "Eldrith", Title = "Eldrith, the Thorn Mother", Shape = BeastShape.Horned, Hip = 9, Length = 12, Girth = 5.2f, Head = 4.8f, Size = "Medium large", Speed = 10, Hp = 4800, Damage = 72, Radius = 7.5f, Level = 5, Tithe = 1600, Dress = "plates",
                NeckSegs = 2, NeckLen = 3.4f, NeckPitch = 6, NeckRoot = v(0, .9f, 7.2f), TailSegs = 6, TailLen = 11, TailRoot = v(0, .6f, -7.4f),
                Hide = new Color(.27f, .27f, .18f), Belly = new Color(.33f, .30f, .22f), Eye = Models.Ember,
                Legs = new[]
                {
                    new LegSpec(v(3.7f, -.6f, 4.8f), v(4.6f, 0, 5.4f), v(.6f, 0, -1), 4.9f, 5.1f, 0, 1.6f, 0), new LegSpec(v(-3.7f, -.6f, 4.8f), v(-4.6f, 0, 5.4f), v(-.6f, 0, -1), 4.9f, 5.1f, 0, 1.6f, 1),
                    new LegSpec(v(3.9f, -.3f, -5), v(4.6f, 0, -4.8f), v(.3f, 0, 1), 5.2f, 5.2f, 0, 1.8f, 1), new LegSpec(v(-3.9f, -.3f, -5), v(-4.6f, 0, -4.8f), v(-.3f, 0, 1), 5.2f, 5.2f, 0, 1.8f, 0),
                }
            },
        };

        /// <summary>Pack hunters met on foot: Vharn's frame, scaled down.</summary>
        public static readonly BeastSpec Raptor = new BeastSpec
        {
            Size = "Small", Name = "Carrion Runner", Title = "Carrion Runner", Shape = BeastShape.Theropod, Hip = 11.5f, Length = 9, Girth = 2.7f, Head = 4.4f, Speed = 8.5f, Hp = 70, Damage = 15, Scale = .135f, Radius = .7f, Level = 2, Tithe = 45, Dress = "crest",
            NeckSegs = 3, NeckLen = 6.8f, NeckPitch = -48, NeckRoot = v(0, 1.2f, 6.2f), TailSegs = 6, TailLen = 17, TailRoot = v(0, .7f, -5.4f), Hide = new Color(.34f, .26f, .18f), Belly = new Color(.56f, .48f, .36f), Eye = Models.Baleful,
            Legs = new[] { new LegSpec(v(2f, .1f, -1), v(2.4f, 0, .5f), v(.1f, 0, 1), 5.8f, 6f, 3.2f, .95f, 0), new LegSpec(v(-2f, .1f, -1), v(-2.4f, 0, .5f), v(-.1f, 0, 1), 5.8f, 6f, 3.2f, .95f, 1) }
        };

        public static Sculpt Body(BeastSpec b)
        {
            var s = new Sculpt(31) { Default = Hide, Jitter = .03f }; float L = b.Length, G = b.Girth;
            int n = 13; var p = new Vector3[n]; var r = new float[n];
            for (int i = 0; i < n; i++)
            {
                float t = i / (n - 1f), z = Mathf.Lerp(-L * .68f, L * .76f, t);
                p[i] = v(0, b.Shape == BeastShape.Horned ? .5f + (float)Math.Sin(t * 3.1f) * .9f : .3f + t * 1.1f + (float)Math.Sin(t * 3.1f) * .5f, z);
                r[i] = G * (.42f + .62f * (float)Math.Pow(Math.Sin(Math.PI * (.14 + t * .74)), .8));
            }
            s.Tube(p, r, 20, b.Hide, b.Hide, .025f, .82f);
            foreach (var l in b.Legs) // shoulder and haunch
                s.Blob(v(l.Hip.x * .72f, l.Hip.y + l.Thick * .35f, l.Hip.z), v(l.Thick * 1.25f, l.Upper * .42f, l.Thick * 1.75f), b.Hide, b.Hide, 8, 12, .03f);
            for (int i = 0; i < s.V.Count; i += 3) if (s.N[i].y < -.35f) s.C[i] = s.C[i + 1] = s.C[i + 2] = Color.Lerp(s.C[i], Plain(b.Belly), .8f);
            s.Smooth(.2f); Mark(s, b, 1);
            Dress(s, b, p, r);
            (Vector3, float) Along(float t) { float f = Mathf.Clamp01(1 - t * .94f - .03f) * (n - 1); int k = Math.Min(n - 2, (int)f); return (Vector3.Lerp(p[k], p[k + 1], f - k), Mathf.Lerp(r[k], r[k + 1], f - k)); }
            Scutes(s, b, b.Shape == BeastShape.Sauropod ? 22 : 15, .82f, Along);
            for (int d = -1; d <= 1; d += 2) for (int row = 0; row < 2; row++) for (int i = 0; i < 9; i++) // keeled scales down the flanks
            {
                var (c, R) = Along(.08f + i * .1f); float a = 1.0f + row * .42f, k = G * (.10f - row * .02f); var o = v(d * (float)Math.Sin(a), (float)Math.Cos(a), 0); var q = c + o * (R - k * .3f); s.Tube(new[] { q, q + o * k * .7f + v(0, 0, -k * .5f), q + o * k * 1.5f + v(0, 0, -k * 2.4f) }, new[] { k, k * .62f, .02f }, 5, b.Hide, Models.Horn);
            }
            return s;
        }

        // Everything on a beast grew there: horn, quill, plate and scar. Nothing built, nothing worn.
        static readonly Color Quill = new Color(.30f, .115f, .075f);

        /// <summary>Darkens the back and lays bars or blotches over it, the way real hides are marked.</summary>
        static Sculpt Mark(Sculpt s, BeastSpec b, int seed)
        {
            for (int i = 0; i < s.V.Count; i += 3)
            {
                Vector3 m = (s.V[i] + s.V[i + 1] + s.V[i + 2]) / 3; float up = Mathf.Clamp01(s.N[i].y * .9f + .25f), w;
                if (b.Shape == BeastShape.Theropod) w = Math.Sin(m.z * 2.1f + Math.Sin(m.y * 1.3f + seed) * 1.4f) > .25 ? .55f : .06f; else w = .3f + .5f * (float)Math.Sin(m.z * .9f + seed) * (float)Math.Sin(m.y * 1.1f + m.x * .8f);
                float k = 1 - Mathf.Clamp01(up * (.25f + w)); s.C[i] = Dim(s.C[i], k); s.C[i + 1] = Dim(s.C[i + 1], k); s.C[i + 2] = Dim(s.C[i + 2], k);
            }
            return s;
        }
/// <summary>Overlapping belly plates, like the underside of a crocodile or a snake. at(t) gives centre and radius along the part.</summary>
        static void Scutes(Sculpt s, BeastSpec b, int n, float half, Func<float, (Vector3 c, float r)> at)
        {
            for (int i = 0; i < n; i++)
            {
                var (c0, r0) = at(i / (float)n); var (c1, r1) = at((i + 1.25f) / n); r0 *= 1.012f; r1 *= 1.045f; Color c = Dim(Plain(b.Belly), i % 2 == 0 ? .92f : 1.06f);
                for (int k = 0; k < 6; k++)
                {
                    double a0 = -Math.PI / 2 + half * (k / 3.0 - 1), a1 = -Math.PI / 2 + half * ((k + 1) / 3.0 - 1); Vector3 O(Vector3 o, float r, double a) => o + v((float)Math.Cos(a) * r, (float)Math.Sin(a) * r, 0);
                    s.Sheet(O(c0, r0, a0), O(c0, r0, a1), O(c1, r1, a1), O(c1, r1, a0), c);
                }
            }
        }
        /// <summary>A horn that sweeps back from a skull and hooks up at the tip.</summary>
        static void Horn(Sculpt s, Vector3 o, Vector3 back, float len, float r, float hook)
        {
            var u = v(0, 1, 0); s.Tube(new[] { o - back * len * .08f, o + back * len * .32f + u * len * .05f, o + back * len * .68f + u * len * hook * .35f, o + back * len + u * len * hook }, new[] { r, r * .82f, r * .5f, .012f }, 8, Models.Horn, Models.Horn, .05f);
            for (int i = 1; i < 5; i++) { float t = i * .13f; var q = o + back * len * t + u * len * .04f * i * .5f; s.Tube(new[] { q, q + back * r * .3f }, new[] { r * (1.1f - t * .7f), r * (1.02f - t * .7f) }, 8, Models.Horn, Models.Horn); }
        }
        static Color Dim(Color c, float k) => new Color(c.r * k, c.g * k, c.b * k, c.a);

        static void Dress(Sculpt s, BeastSpec b, Vector3[] p, float[] r)
        {
            float Top(float z) { for (int i = 0; i + 1 < p.Length; i++) if (z <= p[i + 1].z) { float t = Mathf.Clamp01((z - p[i].z) / (p[i + 1].z - p[i].z)); return Mathf.Lerp(p[i].y + r[i], p[i + 1].y + r[i + 1], t); } return p[p.Length - 1].y; }
            if (b.Dress == "spines") // a double ridge of horn, tallest over the shoulders, some snapped off in old fights
                for (int i = 0; i < 13; i++) for (int d = -1; d <= 1; d += 2)
                {
                    float z = -5.9f + i * 1.04f + d * .24f, h = (.9f + 1.7f * (float)Math.Sin(i * .235f)) * s.R(.8f, 1.15f); bool snapped = (i * 7 + d) % 11 == 3; var o = v(d * .75f, Top(z) - .4f, z);
                    s.Tube(new[] { o, o + v(d * .2f, h * .55f, -h * .22f), o + v(d * .28f, snapped ? h * .7f : h, -h * .62f) }, new[] { .42f, .28f, snapped ? .22f : .015f }, 5, Models.Horn, Models.Horn);
                }
            else if (b.Dress == "sail") // paired blades of horn run off the neck and die away along the back
                for (int i = 0; i < 17; i++) for (int d = -1; d <= 1; d += 2)
                {
                    float z = 9.6f - i * 1.15f, h = 3.1f * (float)Math.Pow(1 - i / 18f, 1.2) + .55f; var o = v(d * .8f, Top(z) - .5f, z);
                    s.Tube(new[] { o, o + v(d * .3f, h * .6f, -h * .3f), o + v(d * .4f, h, -h * .8f) }, new[] { .4f, .26f, .02f }, 5, Models.Horn, Models.Horn);
                }
            else if (b.Dress == "plates") // rows of bony scutes, and long quills over the haunches
            {
                for (int row = 0; row < 5; row++) for (int i = 0; i < 10; i++)
                {
                    float a = (row - 2) * .5f, z = -7f + i * 1.45f + (row % 2) * .7f; int k = 0; while (k + 2 < p.Length && p[k + 1].z < z) k++; float t = Mathf.Clamp01((z - p[k].z) / (p[k + 1].z - p[k].z)), R = Mathf.Lerp(r[k], r[k + 1], t), y = Mathf.Lerp(p[k].y, p[k + 1].y, t), size = s.R(.5f, .75f) * (row == 2 ? 1.15f : 1);
                    var n = v((float)Math.Sin(a), (float)Math.Cos(a), 0); var o = v(0, y, z) + n * (R - .15f); s.Tube(new[] { o, o + n * size * .5f, o + n * size * (Math.Abs(row - 2) == 2 ? 2.6f : 1.3f) + v(0, 0, -size * .7f) }, new[] { size, size * .62f, .03f }, 6, Models.Horn, Models.Horn);
                }
                for (int i = 0; i < 26; i++) { float a = s.R(-.9f, .9f), z = s.R(-7f, 1.5f), l = s.R(2.2f, 4.6f); var n = v((float)Math.Sin(a), (float)Math.Cos(a), 0); var o = v(0, Top(z) - 1.6f, z) + n * .9f; s.Rod(o, o + n * (l * .75f) + v(0, .4f, -l * .75f), .11f, .008f, 4, i % 3 == 0 ? Models.Bone : Models.Horn); }
            }
            else // a ragged fan of stiff quills
                for (int i = 0; i < 12; i++) { float z = -5 + i * 1.1f, h = s.R(1.1f, 2.3f); s.Sheet(v(0, Top(z) - .4f, z - .4f), v(0, Top(z) - .4f, z + .6f), v(0, Top(z) + h, z - 1.2f), v(0, Top(z) + h * .8f, z - 1.7f), Quill); }
        }

        public static Sculpt Neck(BeastSpec b, int i)
        {
            var s = new Sculpt(40 + i) { Default = Hide, Jitter = .03f }; float len = b.NeckLen / b.NeckSegs, a = b.Girth * (b.Shape == BeastShape.Sauropod ? .50f : .62f), e = b.Shape == BeastShape.Sauropod ? .95f : a * .72f;
            float r0 = Mathf.Lerp(a, e, i / (float)b.NeckSegs), r1 = Mathf.Lerp(a, e, (i + 1f) / b.NeckSegs);
            s.Tube(new[] { v(0, 0, -len * .18f), v(0, 0, len * .5f), v(0, 0, len * 1.04f) }, new[] { r0, (r0 + r1) * .5f, r1 }, 16, b.Hide, b.Hide, .06f, .9f);
            for (int k = 0; k < s.V.Count; k += 3) if (s.N[k].y < -.4f) s.C[k] = s.C[k + 1] = s.C[k + 2] = Plain(b.Belly);
            s.Smooth(.2f); Mark(s, b, i);
            Scutes(s, b, Math.Max(3, (int)(len * 1.6f)), .85f, t => (v(0, 0, len * (1 - t)), Mathf.Lerp(r1, (r0 + r1) * .5f, Math.Min(1, t * 2)) + (t > .5f ? (r0 - r1) * (t - .5f) : 0)));
            if (b.Dress == "spines") for (int d = -1; d <= 1; d += 2) s.Tube(new[] { v(d * .5f, r1 * .8f, len * .35f), v(d * .65f, r1 + .8f, len * .1f), v(d * .7f, r1 + 1.3f, -len * .25f) }, new[] { .36f, .24f, .015f }, 5, Models.Horn, Models.Horn);
            if (b.Dress == "sail") for (int d = -1; d <= 1; d += 2) for (int k = 0; k < 2; k++) { float h = 1.5f + 2.6f * (float)Math.Sin(Math.PI * (.12 + .8 * (b.NeckSegs - i - k * .5f) / b.NeckSegs)), z = len * (.25f + k * .5f); s.Tube(new[] { v(d * .35f, r1 * .75f, z), v(d * .7f, r1 + h * .5f, z - h * .3f), v(d * .85f, r1 + h * .85f, z - h * .85f) }, new[] { .32f, .2f, .015f }, 5, Models.Horn, Models.Horn); }
            if (b.Dress == "crest") s.Sheet(v(0, r1 * .6f, 0), v(0, r1 * .6f, len), v(0, r1 + 1.8f, len * .4f), v(0, r1 + 1.6f, -.2f), Quill);
            return s;
        }
        public static Sculpt Tail(BeastSpec b, int i)
        {
            var s = new Sculpt(60 + i) { Default = Hide, Jitter = .03f }; float len = b.TailLen / b.TailSegs, a = b.Girth * .6f, t0 = i / (float)b.TailSegs, t1 = (i + 1f) / b.TailSegs;
            float r0 = a * (float)Math.Pow(1 - t0, .85) + .12f, r1 = a * (float)Math.Pow(1 - t1, .85) + .1f;
            s.Tube(new[] { v(0, 0, len * .15f), v(0, 0, -len * 1.04f) }, new[] { r0, r1 }, 14, b.Hide, b.Hide, .05f, .9f); s.Smooth(.3f); Mark(s, b, i);
            Scutes(s, b, 4, .8f, t => (v(0, 0, -len * t), Mathf.Lerp(r0, r1, t)));
            if (b.Dress == "spines" || b.Dress == "sail") s.Rod(v(0, r1 * .8f, -len * .4f), v(0, r1 + 1.1f * (1 - t0) + .3f, -len * .9f), .28f, .02f, 5, Models.Horn);
            if (b.Dress == "plates") for (int d = -1; d <= 1; d += 2) s.Rod(v(d * r1 * .7f, r1 * .4f, -len * .5f), v(d * (r1 + 1.3f), r1 + .5f, -len * .8f), .28f, .01f, 5, Models.Horn);
            if (i == b.TailSegs - 1 && b.Dress == "plates") { s.Blob(v(0, .1f, -len - 1.1f), v(1.75f, 1.05f, 1.6f), Models.Horn, Models.Bone, 7, 11, .12f); for (int k = 0; k < 8; k++) { float q = k * .785f; s.Rod(v((float)Math.Cos(q) * 1.4f, .1f, -len - 1.1f + (float)Math.Sin(q) * 1.2f), v((float)Math.Cos(q) * 2.7f, .25f, -len - 1.1f + (float)Math.Sin(q) * 2.4f), .34f, .015f, 5, Models.Horn); } } // a club of fused bone
            if (i == b.TailSegs - 1 && b.Dress == "sail") for (int d = -1; d <= 1; d += 2) for (int k = 0; k < 2; k++) s.Rod(v(0, .1f, -len * (.35f + k * .4f)), v(d * 1.9f, .9f, -len * (.7f + k * .5f)), .24f, .015f, 5, Models.Horn);
            return s;
        }
        /// <summary>Skull and jaw, hinged at the origin. +Z is forward.</summary>
        public static Sculpt Head(BeastSpec b, bool jaw)
        {
            var s = new Sculpt(jaw ? 81 : 80) { Default = Hide, Jitter = .03f }; float H = b.Head; int teeth = b.Shape == BeastShape.Theropod ? 7 : 5;
            if (b.Shape == BeastShape.Horned)
            {
                if (jaw) return s.Tube(new[] { v(0, -.9f, .2f), v(0, -1.3f, H * .6f), v(0, -1f, H * .98f) }, new[] { 1.15f, .75f, .12f }, 7, b.Hide, Models.Bone);
                s.Tube(new[] { v(0, .3f, -.6f), v(0, .5f, H * .3f), v(0, 0, H * .75f), v(0, -.9f, H * 1.12f) }, new[] { 1.9f, 1.75f, 1.05f, .1f }, 14, b.Hide, Models.Bone, .03f); s.Smooth(.3f);
                for (int i = 0; i < 13; i++) // frill edged with horn
                {
                    double a0 = Math.PI * (-.12 + 1.24 * i / 13), a1 = Math.PI * (-.12 + 1.24 * (i + 1) / 13), m = (a0 + a1) / 2; float R = 4.6f + (i % 2) * .5f;
                    Vector3 q(double a, float rad, float z) => v((float)Math.Cos(a) * rad, .5f + (float)Math.Sin(a) * rad, z);
                    s.Sheet(q(a0, 1.5f, -.1f), q(a1, 1.5f, -.1f), q(a1, R, -1.9f), q(a0, R, -1.9f), Color.Lerp(b.Hide, Quill, .25f + (i % 2) * .4f)); s.Rod(q(m, R - .3f, -1.8f), q(m, R + (i % 2 == 0 ? 2.4f : 1.2f), -2.5f), .36f, .01f, 5, Models.Horn);
                }
                for (int d = -1; d <= 1; d += 2) { s.Tube(new[] { v(d * 1f, 1.6f, 1.1f), v(d * 1.6f, 3f, 3.2f), v(d * 1.4f, 3.7f, 6.4f) }, new[] { .62f, .42f, .03f }, 7, Models.Bone, Models.Bone); s.Blob(v(d * 1.56f, .8f, 1.6f), v(.2f, .22f, .27f), Glow(b.Eye, .5f), Glow(b.Eye, .5f), 5, 8, 0); s.Box(v(d * 1.55f, 1.12f, 1.55f), v(.5f, .22f, .95f), Quaternion.Euler(10, 0, d * -14), b.Hide); }
                for (int d = -1; d <= 1; d += 2) { Horn(s, v(d * 1.45f, .1f, -.1f), v(d * .75f, -.12f, -1).normalized, 3f, .46f, .15f); for (int i = 0; i < 3; i++) s.Rod(v(d * (1.45f - i * .2f), -.45f, .7f + i * .9f), v(d * (2.3f - i * .25f), -.95f, .1f + i * .8f), .2f, .015f, 5, Models.Horn); }
                return s.Rod(v(0, .7f, H * .7f), v(0, 2.5f, H * .95f), .46f, .02f, 6, Models.Bone);
            }
            float w = b.Shape == BeastShape.Sauropod ? .42f : .30f, tall = b.Shape == BeastShape.Sauropod ? .3f : .27f;
            if (jaw)
            {
                s.Tube(new[] { v(0, -H * .1f, -H * .06f), v(0, -H * .2f, H * .4f), v(0, -H * .15f, H * .94f) }, new[] { H * .2f, H * .15f, H * .08f }, 7, b.Hide, b.Belly, .04f, w * 4.4f);
                for (int d = -1; d <= 1; d += 2) for (int i = 0; i < teeth; i++) { float z = H * (.34f + .58f * i / teeth); s.Rod(v(d * H * .15f, -H * .09f, z), v(d * H * .15f, H * .04f, z + .05f * H), H * .028f, .005f, 4, Models.Bone); }
                for (int i = 0; i < 4; i++) s.Rod(v(0, -H * (.33f - i * .01f), H * (.12f + i * .19f)), v(0, -H * (.47f - i * .025f), H * (-.02f + i * .19f)), H * .034f, .01f, 5, Models.Horn); // chin spines
                return s;
            }
            s.Tube(new[] { v(0, H * .06f, -H * .22f), v(0, H * .16f, H * .14f), v(0, H * .1f, H * .58f), v(0, H * .04f, H * 1.02f) }, new[] { H * .25f, H * tall, H * .19f, H * .1f }, 14, b.Hide, b.Hide, .03f, w * 3.4f); s.Smooth(.3f);
            for (int d = -1; d <= 1; d += 2)
            {
                s.Blob(v(d * H * .225f, H * .235f, H * .26f), v(H * .034f, H * .036f, H * .045f), Glow(b.Eye, .5f), Glow(b.Eye, .5f), 5, 8, 0); s.Box(v(d * H * .2f, H * .32f, H * .24f), v(H * .13f, H * .07f, H * .28f), Quaternion.Euler(8, 0, d * 12), b.Hide);
                for (int i = 0; i < teeth; i++) { float z = H * (.36f + .6f * i / teeth); s.Rod(v(d * H * .165f, -H * .03f, z), v(d * H * .165f, -H * (.13f + .04f * (i % 2)), z + .03f * H), H * .032f, .005f, 4, Models.Bone); }
                bool great = b.Dress == "spines"; float L = H * (great ? 1.15f : b.Dress == "sail" ? .95f : .5f), R = H * (great ? .095f : .065f);
                Horn(s, v(d * H * .17f, H * .33f, H * .02f), v(d * .32f, .28f, -1).normalized, L, R, .28f); Horn(s, v(d * H * .24f, H * .16f, -H * .04f), v(d * .5f, .02f, -1).normalized, L * .55f, R * .72f, .1f);
                for (int i = 0; i < 3; i++) s.Rod(v(d * H * .22f, H * (.02f - i * .02f), H * (.02f + i * .11f)), v(d * H * (.36f - i * .04f), -H * (.03f + i * .02f), H * (-.16f + i * .1f)), H * .034f, .01f, 5, Models.Horn); // cheek spikes
                s.Blob(v(d * H * .075f, H * .125f, H * .95f), v(H * .04f, H * .035f, H * .06f), b.Hide, b.Hide, 4, 7, .05f); s.Blob(v(d * H * .1f, H * .135f, H * .985f), v(H * .017f, H * .014f, H * .02f), Models.Char, Models.Char, 3, 6, 0); // nostrils
                if (b.Dress == "spines") { for (int i = 0; i < 4; i++) s.Rod(v(d * H * .1f, H * (.33f - i * .035f), H * (.4f + i * .13f)), v(d * H * .13f, H * (.42f - i * .04f), H * (.37f + i * .13f)), H * .035f, .01f, 5, Models.Horn); }
            }
            if (b.Dress == "sail") for (int i = 0; i < 3; i++) s.Rod(v(0, H * (.36f - i * .05f), H * (.05f + i * .16f)), v(0, H * (.56f - i * .1f), H * (-.12f + i * .13f)), H * .055f, .02f, 5, Models.Horn);
            if (b.Dress == "crest") s.Sheet(v(0, H * .3f, H * .3f), v(0, H * .3f, -H * .2f), v(0, H * .9f, -H * .8f), v(0, H * .8f, -H * .3f), Quill);
            return s;
        }
        public static Sculpt Bone(BeastSpec b, float len, float r, int part)
        {
            var s = new Sculpt(90 + part) { Default = Hide, Jitter = .03f };
            float a = part == 0 ? 1.15f : part == 1 ? .72f : .46f, m = part == 0 ? 1.2f : part == 1 ? .74f : .42f, e = part == 0 ? .68f : part == 1 ? (b.Legs[0].Meta > 0 ? .42f : .66f) : .5f;
            s.Tube(new[] { v(0, 0, -r * .3f), v(0, 0, len * .3f), v(0, 0, len + r * .12f) }, new[] { r * a, r * m, r * e }, 14, b.Hide, b.Hide, .03f); return Mark(s.Smooth(.2f), b, part);
        }
        public static Sculpt Foot(BeastSpec b, float r)
        {
            var s = new Sculpt(95) { Default = Hide, Jitter = .03f }; bool claw = b.Shape == BeastShape.Theropod;
            if (!claw) { s.Rod(v(0, 0, 0), v(0, r * .9f, 0), r * 1.02f, r * .72f, 9, b.Hide, .05f); for (int i = -1; i <= 1; i++) { var q = Quaternion.Euler(0, i * 34, 0); s.Rod(q * v(0, r * .3f, r * .7f), q * v(0, .05f, r * 1.25f), r * .26f, r * .05f, 5, Models.Bone); } return s; }
            for (int i = -1; i <= 1; i++) { var q = Quaternion.Euler(0, i * 30, 0); s.Tube(new[] { v(0, r * .45f, -r * .1f), q * v(0, r * .42f, r * .9f), q * v(0, r * .2f, r * 1.7f) }, new[] { r * .42f, r * .34f, r * .24f }, 6, b.Hide, b.Hide); s.Rod(q * v(0, r * .26f, r * 1.65f), q * v(0, -.02f, r * 2.5f), r * .2f, .01f, 5, Models.Bone); }
            return s.Rod(v(0, r * .4f, 0), v(0, .05f, -r * .9f), r * .24f, .02f, 5, Models.Bone);
        }
    }
}
