using System;
using UnityEngine;

namespace Wealdfall
{
    /// <summary>A named place on the map. Every site has a wayshrine you can light and travel to.</summary>
    public sealed class Site
    {
        public readonly string Name; public readonly float X, Z, Radius, Height;
        public Site(string name, float x, float z, float radius, float height) { Name = name; X = x; Z = z; Radius = radius; Height = height; }
        public Vector3 Pos => Land.On(X, Z);
    }

    /// <summary>
    /// The shape and colour of the march. Pure maths (no engine calls), so it is identical on every
    /// machine in a multiplayer session and can be checked outside Unity.
    /// </summary>
    public static class Land
    {
        public const float Half = 700f, Cell = 4f, Water = 0f, Limit = 585f;
        const int N = (int)(2 * Half / Cell) + 1;
        static float[] grid;

        public static readonly Site[] Sites =
        {
            new Site("Candlewick Abbey", 0, 0, 62, 15),
            new Site("Harrow Downs", 330, 150, 30, 19),
            new Site("Mere of Saints", -152, 35, 26, 7),
            new Site("The Long Barrows", 70, -330, 34, 24),
            new Site("Gallowswood", 170, 400, 28, 17),
        };

        /// <summary>Flat ground where each giant sleeps. Index matches Giants.All.</summary>
        public static readonly Site[] Arenas =
        {
            new Site("The Gatefall", 440, -120, 62, 21),
            new Site("Reliquary Field", -170, -450, 70, 18),
            new Site("The Briar Close", -120, 420, 60, 14),
        };

        // ---------------------------------------------------------------- noise
        static float Hash(int x, int y)
        {
            unchecked
            {
                uint h = (uint)(x * 374761393 + y * 668265263);
                h = (h ^ (h >> 13)) * 1274126177u;
                return ((h ^ (h >> 16)) & 0xffffff) / 16777215f;
            }
        }
        /// <summary>Smooth value noise, -1..1.</summary>
        public static float Noise(float x, float y)
        {
            int xi = (int)Math.Floor(x), yi = (int)Math.Floor(y);
            float fx = x - xi, fy = y - yi;
            fx = fx * fx * fx * (fx * (fx * 6 - 15) + 10); fy = fy * fy * fy * (fy * (fy * 6 - 15) + 10);
            float a = Hash(xi, yi), b = Hash(xi + 1, yi), c = Hash(xi, yi + 1), d = Hash(xi + 1, yi + 1);
            return ((a + (b - a) * fx) * (1 - fy) + (c + (d - c) * fx) * fy) * 2 - 1;
        }
        public static float Fbm(float x, float y, int octaves)
        {
            float s = 0, a = .5f;
            for (int i = 0; i < octaves; i++) { s += Noise(x, y) * a; x = x * 2.03f + 17.1f; y = y * 2.03f - 9.7f; a *= .5f; }
            return s;
        }
        public static float Smooth(float from, float to, float v)
        {
            float t = Mathf.Clamp01((v - from) / (to - from));
            return t * t * (3 - 2 * t);
        }
        static float Dist(float x, float z, float cx, float cz) { x -= cx; z -= cz; return (float)Math.Sqrt(x * x + z * z); }

        // ---------------------------------------------------------------- height
        const float LakeX = -350, LakeZ = 60;
        static float RiverX(float z) => LakeX + (float)Math.Sin((z - LakeZ) * .013f) * 46;
        static float RiverDist(float x, float z) => z < LakeZ ? 999 : Math.Abs(x - RiverX(z));

        static float Raw(float x, float z)
        {
            float h = 13 + Fbm(x / 240, z / 240, 4) * 26 + Fbm(x / 60 + 40, z / 60, 3) * 4.5f;
            h = Math.Max(h, 2.4f + Noise(x / 30, z / 30) * .6f);
            foreach (var s in Sites) h = Mathf.Lerp(h, s.Height, Smooth(s.Radius * 2.1f, s.Radius, Dist(x, z, s.X, s.Z)));
            foreach (var s in Arenas) h = Mathf.Lerp(h, s.Height, Smooth(s.Radius * 1.8f, s.Radius, Dist(x, z, s.X, s.Z)));
            h = Mathf.Lerp(h, -3.2f, Smooth(165, 95, Dist(x, z, LakeX, LakeZ) + Noise(x / 40, z / 40) * 14));
            h = Mathf.Lerp(h, -1.6f, Smooth(44, 12, RiverDist(x, z)));
            float r = Dist(x, z, 0, 0);
            return h + Smooth(575, 700, r) * (58 + Noise(x / 50, z / 50) * 26);
        }

        public static void Build()
        {
            if (grid != null) return;
            grid = new float[N * N];
            for (int j = 0; j < N; j++) for (int i = 0; i < N; i++) grid[j * N + i] = Raw(i * Cell - Half, j * Cell - Half);
        }

        /// <summary>Ground height, matched to the triangles the terrain mesh draws.</summary>
        public static float Height(float x, float z)
        {
            if (grid == null) Build();
            float gx = Mathf.Clamp((x + Half) / Cell, 0, N - 1.001f), gz = Mathf.Clamp((z + Half) / Cell, 0, N - 1.001f);
            int i = (int)gx, j = (int)gz; float u = gx - i, v = gz - j;
            float a = grid[j * N + i], b = grid[j * N + i + 1], c = grid[(j + 1) * N + i], d = grid[(j + 1) * N + i + 1];
            return u + v <= 1 ? a + (b - a) * u + (c - a) * v : d + (c - d) * (1 - u) + (b - d) * (1 - v);
        }
        public static Vector3 On(float x, float z, float lift = 0) => new Vector3(x, Height(x, z) + lift, z);
        public static Vector3 On(Vector3 p, float lift = 0) => On(p.x, p.z, lift);
        public static Vector3 Normal(float x, float z)
        {
            const float e = 2.5f;
            return new Vector3(Height(x - e, z) - Height(x + e, z), 2 * e, Height(x, z - e) - Height(x, z + e)).normalized;
        }

        /// <summary>Distance to the nearest worn road between the abbey and each site.</summary>
        public static float RoadDist(float x, float z)
        {
            float best = 999, wob = Noise(x / 38, z / 38) * 9;
            for (int k = 1; k < Sites.Length; k++)
            {
                float bx = Sites[k].X, bz = Sites[k].Z, t = Mathf.Clamp01((x * bx + z * bz) / (bx * bx + bz * bz));
                best = Math.Min(best, Math.Abs(Dist(x, z, bx * t, bz * t) + wob * Smooth(0, .12f, t) * Smooth(1, .88f, t)));
            }
            return best;
        }

        /// <summary>How thick the grass grows here, 0..1.</summary>
        public static float Grass(float x, float z)
        {
            float h = Height(x, z);
            float g = Smooth(.7f, 2.2f, h) * Smooth(.80f, .92f, Normal(x, z).y) * Smooth(2.2f, 5f, RoadDist(x, z));
            foreach (var s in Sites) g *= .25f + .75f * Smooth(s.Radius * .35f, s.Radius * .8f, Dist(x, z, s.X, s.Z));
            foreach (var s in Arenas) g *= .35f + .65f * Smooth(s.Radius * .4f, s.Radius, Dist(x, z, s.X, s.Z));
            return g * Mathf.Clamp01(1.05f + Noise(x / 22, z / 22) * .5f);
        }

        static readonly Color Lush = new Color(.24f, .34f, .15f), Pale = new Color(.36f, .38f, .20f), Deep = new Color(.15f, .25f, .14f),
            Dirt = new Color(.28f, .24f, .18f), Rock = new Color(.27f, .285f, .275f), Shore = new Color(.33f, .31f, .24f);

        public static Color Tint(float x, float z)
        {
            float n = Noise(x / 90 + 7, z / 90), m = Noise(x / 14, z / 14);
            Color c = Color.Lerp(Lush, n > 0 ? Pale : Deep, Math.Abs(n) * .9f);
            c = Color.Lerp(c, Pale, Math.Max(0, m) * .22f);
            float h = Height(x, z);
            c = Color.Lerp(Shore, c, Smooth(.4f, 2.4f, h));
            c = Color.Lerp(c, Dirt, Smooth(5, 1.6f, RoadDist(x, z)) * .85f);
            foreach (var s in Sites) c = Color.Lerp(c, Dirt, Smooth(s.Radius * .7f, s.Radius * .2f, Dist(x, z, s.X, s.Z)) * .55f);
            foreach (var s in Arenas) c = Color.Lerp(c, Dirt, Smooth(s.Radius, s.Radius * .3f, Dist(x, z, s.X, s.Z)) * .5f);
            return Color.Lerp(Rock, c, Smooth(.72f, .9f, Normal(x, z).y));
        }

        /// <summary>The ring of peaks that closes the horizon. r runs from the map edge outwards.</summary>
        public static float Mountain(float x, float z)
        {
            float r = Dist(x, z, 0, 0), ridge = 0, a = .55f, px = x / 520 + 3, pz = z / 520 - 5;
            for (int i = 0; i < 7; i++) { float n = 1 - Math.Abs(Noise(px, pz)); ridge += n * n * a; px = px * 2.1f + 5; pz = pz * 2.1f - 3; a *= .5f; }
            return 30 + Smooth(690, 1350, r) * ridge * 520 * (1 + .45f * Noise(x / 700, z / 700)) - Smooth(1500, 2000, r) * 260;
        }

        public static Vector3 MountainNormal(float x, float z)
        {
            const float e = 7;
            return new Vector3(Mountain(x - e, z) - Mountain(x + e, z), 2 * e, Mountain(x, z - e) - Mountain(x, z + e)).normalized;
        }
        public static Color PeakTint(float height, float up)
        {
            Color c = Color.Lerp(new Color(.19f, .21f, .225f), new Color(.19f, .25f, .16f), Smooth(.62f, .85f, up) * Smooth(200, 90, height));
            return Color.Lerp(c, new Color(.66f, .70f, .75f), Smooth(190, 300, height) * Smooth(.36f, .66f, up));
        }

        public static string RegionName(float x, float z)
        {
            foreach (var s in Arenas) if (Dist(x, z, s.X, s.Z) < s.Radius * 1.5f) return s.Name;
            foreach (var s in Sites) if (Dist(x, z, s.X, s.Z) < s.Radius * 2f) return s.Name;
            if (Height(x, z) < 0) return "The Drowned Mere";
            return "The Green March";
        }

        /// <summary>Keeps a point inside the walkable march.</summary>
        public static Vector3 Clamp(Vector3 p)
        {
            float r = Dist(p.x, p.z, 0, 0);
            if (r > Limit) { p.x *= Limit / r; p.z *= Limit / r; }
            return p;
        }
    }
}
