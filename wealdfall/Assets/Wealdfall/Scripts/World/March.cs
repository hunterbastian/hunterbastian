using System.Collections.Generic;
using UnityEngine;
using UnityEngine.Rendering;

namespace Wealdfall
{
    /// <summary>Builds the march: terrain tiles, peaks, water, woods, ruins, and the things that block your way.</summary>
    public sealed class March : MonoBehaviour
    {
        struct Post { public float X, Z, R; public bool Tall; }
        const float Bucket = 20f;
        static readonly Dictionary<int, List<Post>> posts = new Dictionary<int, List<Post>>();
        public static readonly List<Gather> Nodes = new List<Gather>();
        public static readonly List<Vector3> Fires = new List<Vector3>();
        public const int TreeLayer = 8;

        public static March Build()
        {
            var m = new GameObject("The March").AddComponent<March>();
            posts.Clear(); Nodes.Clear(); Fires.Clear(); Land.Build();
            m.Terrain(); m.Peaks(); m.WaterPlane(); m.Woods(); m.Stonework(); m.Lights();
            foreach (var p in Scenery.Resources()) Nodes.Add(Gather.Spawn(p, m.transform));
            return m;
        }

        void Terrain()
        {
            const int tiles = 10, cells = 35; float size = cells * Land.Cell;
            for (int tz = 0; tz < tiles; tz++) for (int tx = 0; tx < tiles; tx++)
            {
                float ox = -Land.Half + tx * size, oz = -Land.Half + tz * size; const int n = cells + 1;
                var v = new Vector3[n * n]; var nn = new Vector3[n * n]; var c = new Color32[n * n]; var uv = new Vector2[n * n]; var t = new int[cells * cells * 6];
                for (int j = 0; j < n; j++) for (int i = 0; i < n; i++)
                {
                    float x = ox + i * Land.Cell, z = oz + j * Land.Cell; int k = j * n + i;
                    v[k] = new Vector3(i * Land.Cell, Land.Height(x, z), j * Land.Cell); nn[k] = Land.Normal(x, z); Color q = Land.Tint(x, z); q.a = 0; c[k] = q; uv[k] = new Vector2(nn[k].y < .8f ? Sculpt.Rock : Sculpt.Earth, 0);
                }
                for (int j = 0, k = 0; j < cells; j++) for (int i = 0; i < cells; i++)
                {
                    int a = j * n + i; t[k++] = a; t[k++] = a + n; t[k++] = a + 1; t[k++] = a + 1; t[k++] = a + n; t[k++] = a + n + 1;
                }
                var mesh = new Mesh { name = "Tile" }; mesh.vertices = v; mesh.normals = nn; mesh.colors32 = c; mesh.uv = uv; mesh.triangles = t; mesh.RecalculateBounds();
                Art.Put("Tile", mesh, transform, new Vector3(ox, 0, oz), null, false);
            }
        }

        void Peaks()
        {
            const int A = 512, Rn = 72, arcs = 8;
            for (int part = 0; part < arcs; part++) // separate arcs, so the ones behind you are culled
            {
                int w = A / arcs + 1, h = Rn + 1; var v = new Vector3[w * h]; var n = new Vector3[w * h]; var c = new Color32[w * h]; var uv = new Vector2[w * h]; var t = new int[(w - 1) * Rn * 6];
                System.Threading.Tasks.Parallel.For(0, w, a =>
                {
                    float an = Mathf.PI * 2 * (part * (w - 1) + a) / A;
                    for (int r = 0; r < h; r++)
                    {
                        float k = r / (float)Rn, rad = 640 + k * k * 1500, x = Mathf.Cos(an) * rad, z = Mathf.Sin(an) * rad; int i = r * w + a;
                        Vector3 up = Land.MountainNormal(x, z); float y = r == 0 ? 20 : Land.Mountain(x, z); Color col = Land.PeakTint(y, up.y); col.a = 0;
                        v[i] = new Vector3(x, y, z); n[i] = up; c[i] = col; uv[i] = new Vector2(6, 0);
                    }
                });
                for (int a = 0, i = 0; a < w - 1; a++) for (int r = 0; r < Rn; r++) { int p = r * w + a; t[i++] = p; t[i++] = p + 1; t[i++] = p + w; t[i++] = p + 1; t[i++] = p + w + 1; t[i++] = p + w; }
                var m = new Mesh { name = "Peaks", indexFormat = IndexFormat.UInt32, vertices = v, normals = n, colors32 = c, uv = uv, triangles = t }; m.RecalculateBounds();
                Art.Put("Peaks", m, transform, Vector3.zero, null, false);
            }
        }

        void WaterPlane()
        {
            var m = new Mesh { name = "Mere" }; const float s = 640;
            m.vertices = new[] { new Vector3(-s, 0, -s), new Vector3(-s, 0, s), new Vector3(s, 0, s), new Vector3(s, 0, -s) };
            m.normals = new[] { Vector3.up, Vector3.up, Vector3.up, Vector3.up }; m.triangles = new[] { 0, 1, 2, 0, 2, 3 }; m.RecalculateBounds();
            Art.Put("Mere", m, transform, new Vector3(0, Land.Water, 0), Art.Water, false);
        }

        void Woods()
        {
            var tiles = new Dictionary<int, List<CombineInstance>>();
            void Add(Placed p, Mesh mesh)
            {
                int k = Mathf.FloorToInt((p.P.x + 700) / 140) + Mathf.FloorToInt((p.P.z + 700) / 140) * 64;
                if (!tiles.TryGetValue(k, out var l)) tiles[k] = l = new List<CombineInstance>();
                l.Add(new CombineInstance { mesh = mesh, transform = Matrix4x4.TRS(p.P, Quaternion.Euler(0, p.Yaw, 0), Vector3.one * p.Scale) });
            }
            foreach (var p in Scenery.Trees()) { var q = p; Add(p, Art.Get("tree" + p.Kind, () => Models.Tree(q.Kind))); Block(p.P.x, p.P.z, .8f * p.Scale, false); }
            foreach (var p in Scenery.Boulders()) { var q = p; Add(p, Art.Get("boulder" + p.Kind, () => Models.Boulder(q.Kind))); if (p.Scale > .7f) Block(p.P.x, p.P.z, 1.3f * p.Scale, false); }
            foreach (var p in Scenery.Remnants())
            {
                var q = p; if (p.Kind == 3) { Fires.Add(p.P + Vector3.up * 2.6f); Block(p.P.x, p.P.z, .8f, false); }
                Add(p, Art.Get("grim" + p.Kind + (p.Seed % 3), () => Models.Grim(q.Kind, q.Seed % 3))); if (p.Kind == 2) Block(p.P.x, p.P.z, .4f, false);
            }
            foreach (var kv in tiles)
            {
                var m = new Mesh { name = "Wood", indexFormat = IndexFormat.UInt32 }; m.CombineMeshes(kv.Value.ToArray(), true, true); m.RecalculateBounds();
                Art.Put("Wood", m, transform, Vector3.zero).gameObject.layer = TreeLayer;
            }
        }

        void Stonework()
        {
            foreach (var p in Scenery.Ruins())
            {
                var q = p; var t = Art.Put("Ruin", Art.ToMesh(Models.Ruin(q.Kind, q.Seed), "ruin"), transform, p.P); t.localRotation = Quaternion.Euler(0, p.Yaw, 0); t.localScale = Vector3.one * p.Scale;
                void B(float x, float z, float r) { Vector3 w = t.TransformPoint(new Vector3(x, 0, z)); Block(w.x, w.z, r * p.Scale, true); }
                switch (p.Kind)
                {
                    case 0: for (int i = 0; i < 5; i++) for (int d = -1; d <= 1; d += 2) { B(d * 7, -20 + i * 10, 1.3f); if (i < 4 && (i + d) % 3 != 0) { B(d * 7, -17 + i * 10, 1.5f); B(d * 7, -13 + i * 10, 1.5f); } } B(-7, 25, 3); B(7, 25, 3); B(-3, 25, 2); B(0, 25, 2); B(3, 25, 2); break;
                    case 1: B(0, 0, 4.8f); break;
                    case 2: for (int i = 0; i < 14; i++) B(-13 + i * 2, 0, 1.4f); break;
                    case 3: for (int i = 0; i < 9; i++) { float a = Mathf.PI * 2 * i / 9; B(Mathf.Cos(a) * 9, Mathf.Sin(a) * 9, 1.1f); } break;
                    case 4: B(0, -4, 7.5f); B(0, 3, 7.5f); B(-1.8f, 11, 1); B(1.8f, 11, 1); break;
                    default: B(-13, 0, 3); B(13, 0, 3); break;
                }
            }
            for (int i = 0; i < 6; i++) { var p = Land.On(-26 + (i % 3) * 9, -30 - (i / 3) * 12); int k = i; Art.Put("Tent", Art.Get("tent" + i, () => Models.Tent(Models.Heraldry[k], k)), transform, p).localRotation = Quaternion.Euler(0, i * 40, 0); Block(p.x, p.z, 2.9f, true); }
        }

        /// <summary>One shrine to each region, on the side of the road that leads home.</summary>
        void Lights()
        {
            Shrines.Clear(); for (int i = 0; i < Land.Sites.Length; i++) { var s = Land.Sites[i]; Vector3 p = i == 0 ? Land.On(0, -34) : Land.On(s.X, s.Z); Shrines.Add(p); Art.Put("Shrine", Art.Get("shrine", Models.Shrine), transform, p).localRotation = Quaternion.Euler(0, i == 0 ? 180 : Mathf.Atan2(-s.X, -s.Z) * Mathf.Rad2Deg, 0); Block(p.x, p.z, 1.9f, true); }
        }
        public static readonly List<Vector3> Shrines = new List<Vector3>();

        static int Key(int x, int z) => (x + 512) * 1024 + z + 512;
        static void Block(float x, float z, float r, bool tall)
        {
            var p = new Post { X = x, Z = z, R = r, Tall = tall };
            for (int i = Mathf.FloorToInt((x - r - 6) / Bucket); i <= Mathf.FloorToInt((x + r + 6) / Bucket); i++) for (int j = Mathf.FloorToInt((z - r - 6) / Bucket); j <= Mathf.FloorToInt((z + r + 6) / Bucket); j++)
            { int k = Key(i, j); if (!posts.TryGetValue(k, out var l)) posts[k] = l = new List<Post>(); l.Add(p); }
        }
        /// <summary>Slides a mover out of trunks and masonry and keeps it inside the march. Walkers step over anything that is not tall.</summary>
        public static Vector3 Slide(Vector3 p, float radius, bool strides)
        {
            if (posts.TryGetValue(Key(Mathf.FloorToInt(p.x / Bucket), Mathf.FloorToInt(p.z / Bucket)), out var l))
                foreach (var b in l)
                {
                    if (strides && !b.Tall) continue;
                    float dx = p.x - b.X, dz = p.z - b.Z, min = b.R + radius, d2 = dx * dx + dz * dz;
                    if (d2 >= min * min || d2 < 1e-6f) continue;
                    float d = Mathf.Sqrt(d2); p.x = b.X + dx / d * min; p.z = b.Z + dz / d * min;
                }
            return Land.Clamp(p);
        }
    }

    /// <summary>A gathering spot. Comes back a while after it is taken.</summary>
    public sealed class Gather : MonoBehaviour
    {
        public int Kind; float back; Transform shape;
        public bool Ready => back <= 0;
        public static readonly string[] Names = { "timber", "iron", "relic-bloom" };
        public static Gather Spawn(Placed p, Transform parent)
        {
            var g = Art.Empty("Gather", parent, p.P).gameObject.AddComponent<Gather>(); g.Kind = p.Kind;
            g.shape = Art.Put("Shape", Art.Get("res" + p.Kind, () => Models.Resource(p.Kind)), g.transform, Vector3.zero); g.shape.localRotation = Quaternion.Euler(0, p.Yaw, 0); g.shape.localScale = Vector3.one * p.Scale;
            g.enabled = false; return g;
        }
        public void Take() { back = 90; shape.gameObject.SetActive(false); enabled = true; }
        void Update() { back -= Time.deltaTime; if (back <= 0) { shape.gameObject.SetActive(true); enabled = false; } }
    }
}
