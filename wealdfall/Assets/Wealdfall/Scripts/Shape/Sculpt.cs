using System;
using System.Collections.Generic;
using UnityEngine;

namespace Wealdfall
{
    /// <summary>
    /// A tiny modelling kit. Everything you see is carved from these few shapes: flat-shaded,
    /// vertex-coloured, one material. The stored alpha is the glow amount (0 = lit normally, 1 = pure rune-light).
    /// </summary>
    public sealed class Sculpt
    {
        public readonly List<Vector3> V = new List<Vector3>(), N = new List<Vector3>();
        public readonly List<Color> C = new List<Color>();
        /// <summary>What each vertex is made of; see Surface() in Weald.cginc.</summary>
        public readonly List<float> K = new List<float>();
        public const float Wood = 0, Rock = 1, Metal = 2, Hide = 3, Cloth = 4, Earth = 5;
        /// <summary>Material for colours that are not in the common palette.</summary>
        public float Default = Cloth;
        float kind;
        float KindOf(Color c) => Models.Material(c, Default);
        readonly System.Random rng;
        public float Jitter = .07f;

        // current placement
        Vector3 pos = Vector3.zero; Quaternion rot = Quaternion.identity; float scale = 1;
        public Sculpt(int seed = 1) { rng = new System.Random(seed); }
        public float R(float a, float b) => a + (float)rng.NextDouble() * (b - a);

        public Sculpt At(Vector3 p) => At(p, Quaternion.identity, 1);
        public Sculpt At(Vector3 p, Quaternion q, float s = 1) { pos = p; rot = q; scale = s; return this; }
        public static Vector3 V3(float x, float y, float z) => new Vector3(x, y, z);

        void Face(Vector3 a, Vector3 b, Vector3 c, Color col)
        {
            a = pos + rot * (a * scale); b = pos + rot * (b * scale); c = pos + rot * (c * scale);
            Vector3 n = Vector3.Cross(b - a, c - a);
            if (n.sqrMagnitude < 1e-10f) return;
            n = n.normalized;
            V.Add(a); V.Add(b); V.Add(c); N.Add(n); N.Add(n); N.Add(n); C.Add(col); C.Add(col); C.Add(col); K.Add(kind); K.Add(kind); K.Add(kind);
        }
        /// <summary>A leaf: one ragged triangle, lit as part of the canopy it belongs to.</summary>
        public Sculpt Leaf(Vector3 a, Vector3 b, Vector3 c, Vector3 lit, Color col)
        {
            col = Vary(col); lit = (rot * lit).normalized; if (lit.sqrMagnitude < .5f) lit = Vector3.up; a = pos + rot * (a * scale); b = pos + rot * (b * scale); c = pos + rot * (c * scale);
            foreach (var p in new[] { a, b, c, a, c, b }) { V.Add(p); N.Add(lit); C.Add(col); K.Add(Earth); }
            return this;
        }
        /// <summary>Rounds off shading between faces that meet at a shallow angle, so limbs read as flesh rather than facets.</summary>
        public Sculpt Smooth(float crease = .45f, int fromVertex = 0)
        {
            var at = new Dictionary<long, List<int>>(); long Key(Vector3 p) => ((long)Math.Round(p.x * 200) * 73856093) ^ ((long)Math.Round(p.y * 200) * 19349663) ^ ((long)Math.Round(p.z * 200) * 83492791);
            for (int i = fromVertex; i < V.Count; i++) { long k = Key(V[i]); if (!at.TryGetValue(k, out var l)) at[k] = l = new List<int>(); l.Add(i); }
            var nn = new Vector3[V.Count]; var cc = new Color[V.Count];
            for (int i = fromVertex; i < V.Count; i++)
            {
                Vector3 n = Vector3.zero; float r = 0, g = 0, b = 0; int m = 0;
                foreach (int j in at[Key(V[i])]) if (Vector3.Dot(N[i], N[j]) > crease) { n += N[j]; if (K[i] == K[j] && Math.Abs(C[i].a - C[j].a) < .01f) { r += C[j].r; g += C[j].g; b += C[j].b; m++; } }
                nn[i] = n.normalized; cc[i] = m > 0 ? new Color(r / m, g / m, b / m, C[i].a) : C[i];
            }
            for (int i = fromVertex; i < V.Count; i++) { N[i] = nn[i]; C[i] = cc[i]; }
            return this;
        }
        Color Vary(Color c)
        {
            float k = 1 + R(-Jitter, Jitter);
            return new Color(Mathf.Clamp01(c.r * k), Mathf.Clamp01(c.g * k), Mathf.Clamp01(c.b * k), Mathf.Clamp01(c.a - 2));
        }
        /// <summary>Triangle wound so that it faces away from a point inside the shape.</summary>
        void Out(Vector3 a, Vector3 b, Vector3 c, Vector3 inside, Color col)
        {
            if (Vector3.Dot(Vector3.Cross(b - a, c - a), (a + b + c) / 3f - inside) < 0) { var t = b; b = c; c = t; }
            Face(a, b, c, col);
        }
        void OutQuad(Vector3 a, Vector3 b, Vector3 c, Vector3 d, Vector3 inside, Color col) { Out(a, b, c, inside, col); Out(a, c, d, inside, col); }

        /// <summary>Two-sided sheet: cloth, leaves, pennants.</summary>
        public Sculpt Sheet(Vector3 a, Vector3 b, Vector3 c, Vector3 d, Color col)
        {
            kind = KindOf(col); col = Vary(col);
            Face(a, b, c, col); Face(a, c, d, col); Face(c, b, a, col); Face(d, c, a, col);
            return this;
        }

        public Sculpt Box(Vector3 centre, Vector3 size, Color col) => Box(centre, size, Quaternion.identity, col);
        public Sculpt Box(Vector3 centre, Vector3 size, Quaternion q, Color col, float taper = 1)
        {
            kind = KindOf(col); var p = new Vector3[8];
            for (int i = 0; i < 8; i++)
            {
                float t = (i & 2) != 0 ? taper : 1;
                p[i] = centre + q * V3(((i & 1) != 0 ? .5f : -.5f) * size.x * t, ((i & 2) != 0 ? .5f : -.5f) * size.y, ((i & 4) != 0 ? .5f : -.5f) * size.z * t);
            }
            OutQuad(p[0], p[1], p[3], p[2], centre, Vary(col)); OutQuad(p[4], p[5], p[7], p[6], centre, Vary(col));
            OutQuad(p[0], p[2], p[6], p[4], centre, Vary(col)); OutQuad(p[1], p[3], p[7], p[5], centre, Vary(col));
            OutQuad(p[2], p[3], p[7], p[6], centre, Vary(col)); OutQuad(p[0], p[1], p[5], p[4], centre, Vary(col));
            return this;
        }

        /// <summary>A beam between two points.</summary>
        public Sculpt Beam(Vector3 a, Vector3 b, float w, float h, Color col)
        {
            Vector3 d = b - a; float len = d.magnitude;
            if (len < 1e-4f) return this;
            Vector3 up = Math.Abs(d.y) > len * .95f ? Vector3.forward : Vector3.up;
            return Box((a + b) * .5f, V3(w, h, len), Quaternion.LookRotation(d / len, up), col);
        }

        /// <summary>Tapered tube through a path of points; the workhorse for branches, necks, limbs and columns.</summary>
        public Sculpt Tube(Vector3[] path, float[] radius, int sides, Color from, Color to, float wobble = 0, float flat = 1)
        {
            int n = path.Length; kind = KindOf(from);
            var ring = new Vector3[n][];
            for (int i = 0; i < n; i++)
            {
                Vector3 dir = (path[Math.Min(i + 1, n - 1)] - path[Math.Max(i - 1, 0)]).normalized;
                Vector3 side = Vector3.Cross(Math.Abs(dir.y) > .97f ? Vector3.forward : Vector3.up, dir).normalized, up = Vector3.Cross(dir, side);
                ring[i] = new Vector3[sides];
                for (int k = 0; k < sides; k++)
                {
                    float a = (float)(k * Math.PI * 2 / sides), r = radius[i] * (1 + R(-wobble, wobble));
                    ring[i][k] = path[i] + side * ((float)Math.Cos(a) * r * flat) + up * ((float)Math.Sin(a) * r);
                }
            }
            for (int i = 0; i + 1 < n; i++)
            {
                Color c = Color.Lerp(from, to, n > 2 ? i / (n - 2f) : 0);
                Vector3 mid = (path[i] + path[i + 1]) * .5f;
                for (int k = 0; k < sides; k++)
                {
                    int m = (k + 1) % sides;
                    OutQuad(ring[i][k], ring[i][m], ring[i + 1][m], ring[i + 1][k], mid, Vary(c));
                }
            }
            for (int k = 0; k < sides; k++)
            {
                int m = (k + 1) % sides;
                if (radius[0] > .01f) Out(path[0], ring[0][k], ring[0][m], path[1], Vary(from));
                if (radius[n - 1] > .01f) Out(path[n - 1], ring[n - 1][k], ring[n - 1][m], path[n - 2], Vary(to));
            }
            return this;
        }
        public Sculpt Rod(Vector3 a, Vector3 b, float ra, float rb, int sides, Color col, float wobble = 0) =>
            Tube(new[] { a, b }, new[] { ra, rb }, sides, col, col, wobble);

        /// <summary>A lumpy ellipsoid: boulders, foliage, muscle.</summary>
        public Sculpt Blob(Vector3 centre, Vector3 r, Color low, Color high, int rows = 6, int cols = 9, float lump = .1f)
        {
            kind = KindOf(high); var g = new Vector3[rows + 1, cols];
            for (int i = 0; i <= rows; i++) for (int k = 0; k < cols; k++)
            {
                double p = Math.PI * i / rows, a = Math.PI * 2 * (k + (i & 1) * .5) / cols;
                float m = 1 + (i == 0 || i == rows ? 0 : R(-lump, lump));
                g[i, k] = centre + V3((float)(Math.Sin(p) * Math.Cos(a)) * r.x * m, (float)Math.Cos(p) * r.y * m, (float)(Math.Sin(p) * Math.Sin(a)) * r.z * m);
            }
            for (int i = 0; i < rows; i++) for (int k = 0; k < cols; k++)
            {
                int m = (k + 1) % cols; Color c = Color.Lerp(high, low, i / (rows - 1f));
                Out(g[i, k], g[i, m], g[i + 1, k], centre, Vary(c)); Out(g[i, m], g[i + 1, m], g[i + 1, k], centre, Vary(c));
            }
            return this;
        }

        /// <summary>Planked, boat-like hull. Section widths and keel depths are sampled along +Z.</summary>
        public Sculpt Hull(float z0, float z1, Func<float, float> width, Func<float, float> depth, Func<float, float> top, Color a, Color b, int sections = 9, int planks = 6)
        {
            kind = KindOf(a);
            Vector3 P(int s, int k)
            {
                float t = s / (float)sections; double ang = Math.PI * k / planks;
                return V3((float)Math.Cos(ang) * width(t), top(t) - (float)Math.Pow(Math.Sin(ang), .8) * depth(t), Mathf.Lerp(z0, z1, t));
            }
            for (int s = 0; s < sections; s++)
            {
                float t = (s + .5f) / sections; Vector3 inside = V3(0, top(t) - depth(t) * .3f, Mathf.Lerp(z0, z1, t));
                for (int k = 0; k < planks; k++) OutQuad(P(s, k), P(s + 1, k), P(s + 1, k + 1), P(s, k + 1), inside, Vary((k & 1) == 0 ? a : b));
                OutQuad(P(s, 0), P(s + 1, 0), P(s + 1, planks), P(s, planks), inside, Vary((s & 1) == 0 ? a : b)); // deck boards
            }
            return this;
        }

        /// <summary>Four-sided pitched roof or spire.</summary>
        public Sculpt Spire(Vector3 baseCentre, float half, float height, Color col, int courses = 3)
        {
            kind = KindOf(col);
            for (int c = 0; c < courses; c++)
            {
                float a = 1 - c / (float)courses, b = 1 - (c + 1f) / courses, y0 = height * c / courses, y1 = height * (c + 1) / courses;
                float ra = half * a * 1.08f + .02f, rb = half * b;
                Vector3 q(float r, float y, int i) => baseCentre + V3((i == 0 || i == 3 ? -r : r), y, i < 2 ? -r : r);
                for (int i = 0; i < 4; i++) OutQuad(q(ra, y0, i), q(ra, y0, (i + 1) % 4), q(rb, y1, (i + 1) % 4), q(rb, y1, i), baseCentre + V3(0, y0, 0), Vary(col));
            }
            return this;
        }

        /// <summary>Tint upward faces: moss on stone, lichen on hide.</summary>
        public Sculpt Moss(Color moss, float amount, int fromVertex = 0)
        {
            for (int i = fromVertex; i < V.Count; i += 3)
            {
                if (C[i].a > .05f) continue;
                Vector3 m = (V[i] + V[i + 1] + V[i + 2]) / 3f;
                float k = Mathf.Clamp01((N[i].y - .35f) * 1.6f) * Mathf.Clamp01(amount + Land.Noise(m.x * .8f + 11, m.z * .8f + m.y) * .6f);
                Color c = Color.Lerp(C[i], moss, k); c.a = 0; C[i] = C[i + 1] = C[i + 2] = c;
            }
            return this;
        }
        /// <summary>A colour ready to store straight into C: no glow.</summary>
        public static Color Plain(Color c) => new Color(c.r, c.g, c.b, 0);
        /// <summary>Marks a colour as light-giving. Plain colours have alpha 1, so glow is carried as 2 + amount until it is stored.</summary>
        public static Color Glow(Color c, float amount = 1) => new Color(c.r, c.g, c.b, 2 + amount);
    }
}
