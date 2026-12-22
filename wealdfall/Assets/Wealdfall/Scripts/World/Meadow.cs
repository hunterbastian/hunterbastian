using System.Collections.Generic;
using UnityEngine;

namespace Wealdfall
{
    /// <summary>
    /// Grass, drawn only in a ring round the camera. Patches are plain meshes built a couple per frame
    /// and recycled, so walking never stalls and nothing far away is paid for.
    /// </summary>
    public sealed class Meadow : MonoBehaviour
    {
        const float Patch = 16f; const int G = 9;
        readonly float[] thick = new float[G * G]; readonly Color[] tint = new Color[G * G]; readonly Vector3[] slope = new Vector3[G * G];
        sealed class Tuft { public int X, Z; public Mesh Mesh; public Transform T; public bool Used; }
        readonly Dictionary<long, Tuft> live = new Dictionary<long, Tuft>(); readonly Stack<Tuft> spare = new Stack<Tuft>(); readonly List<long> drop = new List<long>();
        Vector3[] v; Vector3[] n; Color32[] c; int[] t; int blades;
        static readonly Vector4[] tread = new Vector4[8];
        static readonly int EyeId = Shader.PropertyToID("_WealdEye"), TreadId = Shader.PropertyToID("_WealdTread"), WindId = Shader.PropertyToID("_WealdWind");

        public void Configure(int bladesPerPatch)
        {
            if (blades == bladesPerPatch * 4 / 9) return;
            blades = bladesPerPatch * 4 / 9; // counts are per 24 m square; patches are 16 m
            v = new Vector3[blades * 3]; n = new Vector3[blades * 3]; c = new Color32[blades * 3]; t = new int[blades * 3];
            for (int i = 0; i < t.Length; i++) t[i] = i;
            foreach (var kv in live) { Destroy(kv.Value.Mesh); Destroy(kv.Value.T.gameObject); }
            foreach (var s in spare) { Destroy(s.Mesh); Destroy(s.T.gameObject); }
            live.Clear(); spare.Clear();
        }

        void LateUpdate()
        {
            var cam = Camera.main; if (cam == null || blades == 0) return;
            float radius = Quality.GrassRadius; Vector3 f = cam.transform.forward; f.y = 0; Vector3 eye = cam.transform.position + f.normalized * radius * .45f;
            Shader.SetGlobalVector(EyeId, new Vector4(eye.x, eye.y, eye.z, radius)); Shader.SetGlobalVector(WindId, new Vector4(.8f, 0, .6f, 1));
            int k = 0;
            foreach (var a in Actor.All) { if (k >= 8) break; if (a != null && a.gameObject.activeInHierarchy && (a.transform.position - eye).sqrMagnitude < radius * radius) k = a.Tread(tread, k); }
            while (k < 8) tread[k++] = new Vector4(0, -999, 0, .01f);
            Shader.SetGlobalVectorArray(TreadId, tread);

            foreach (var kv in live) kv.Value.Used = false;
            int span = Mathf.CeilToInt(radius / Patch), cx = Mathf.RoundToInt(eye.x / Patch), cz = Mathf.RoundToInt(eye.z / Patch), built = 0;
            for (int ring = 0; ring <= span; ring++) for (int i = -ring; i <= ring; i++) for (int j = -ring; j <= ring; j++)
            {
                if (Mathf.Max(Mathf.Abs(i), Mathf.Abs(j)) != ring || (i * i + j * j) * Patch * Patch > (radius + Patch) * (radius + Patch)) continue;
                int x = cx + i, z = cz + j; long key = ((long)x << 32) ^ (uint)z;
                if (live.TryGetValue(key, out var tuft)) { tuft.Used = true; continue; }
                if (built >= 2) continue;
                built++; live[key] = Grow(x, z);
            }
            drop.Clear(); foreach (var kv in live) if (!kv.Value.Used) drop.Add(kv.Key);
            foreach (long d in drop) { var s = live[d]; s.T.gameObject.SetActive(false); spare.Push(s); live.Remove(d); }
        }

        Tuft Grow(int px, int pz)
        {
            Tuft p;
            if (spare.Count > 0) p = spare.Pop();
            else { p = new Tuft { Mesh = new Mesh { name = "Grass" } }; p.Mesh.MarkDynamic(); p.T = Art.Put("Grass", p.Mesh, transform, Vector3.zero, Art.Grass, false); }
            p.X = px; p.Z = pz; p.Used = true;
            uint s = (uint)(px * 73856093 ^ pz * 19349663) | 1u; float R() { s ^= s << 13; s ^= s >> 17; s ^= s << 5; return (s & 0xffffff) / 16777216f; }
            float ox = px * Patch, oz = pz * Patch, wide = Mathf.Sqrt(1600f / blades); // fewer blades are drawn wider
            // colour, slope and thickness change slowly, so read them on a coarse grid and blend between
            for (int j = 0, q = 0; j < G; j++) for (int i = 0; i < G; i++, q++) { float x = ox + (i / (G - 1f) - .5f) * Patch, z = oz + (j / (G - 1f) - .5f) * Patch; thick[q] = Land.Grass(x, z); tint[q] = Land.Tint(x, z); slope[q] = Land.Normal(x, z); }
            for (int i = 0, k = 0; i < blades; i++, k += 3)
            {
                float fx = R() * (G - 1), fz = R() * (G - 1), x = (fx / (G - 1) - .5f) * Patch, z = (fz / (G - 1) - .5f) * Patch, wx = ox + x, wz = oz + z; int gx = (int)fx, gz = (int)fz, q = gz * G + gx; fx -= gx; fz -= gz;
                float full = Mathf.Lerp(Mathf.Lerp(thick[q], thick[q + 1], fx), Mathf.Lerp(thick[q + G], thick[q + G + 1], fx), fz);
                if (R() > full) { v[k] = v[k + 1] = v[k + 2] = new Vector3(x, -50, z); c[k] = c[k + 1] = c[k + 2] = default; n[k] = n[k + 1] = n[k + 2] = Vector3.up; continue; }
                float h = (.24f + R() * R() * .62f) * (.6f + full * .5f), a = R() * 6.283f, w = (.022f + R() * .022f) * wide, y = Land.Height(wx, wz) - .04f, lean = R() * .3f, la = R() * 6.283f;
                Color g = Color.Lerp(Color.Lerp(tint[q], tint[q + 1], fx), Color.Lerp(tint[q + G], tint[q + G + 1], fx), fz); bool flower = R() > .99f; if (flower) h *= 1.15f;
                Color tip = flower ? (R() > .5f ? new Color(.62f, .60f, .50f) : new Color(.50f, .30f, .34f)) : g; g.a = 0; tip.a = 1;
                float cx = Mathf.Cos(a) * w, cz = Mathf.Sin(a) * w; Vector3 up = Vector3.Lerp(slope[q], slope[q + G + 1], (fx + fz) * .5f);
                v[k] = new Vector3(x - cx, y, z - cz); v[k + 1] = new Vector3(x + Mathf.Cos(la) * lean, y + h, z + Mathf.Sin(la) * lean); v[k + 2] = new Vector3(x + cx, y, z + cz);
                n[k] = n[k + 1] = n[k + 2] = up; c[k] = c[k + 2] = g; c[k + 1] = tip;
            }
            p.Mesh.Clear(); p.Mesh.vertices = v; p.Mesh.normals = n; p.Mesh.colors32 = c; p.Mesh.triangles = t;
            float hy = Land.Height(ox, oz); p.Mesh.bounds = new Bounds(new Vector3(0, hy, 0), new Vector3(Patch + 2, 40, Patch + 2));
            p.T.localPosition = new Vector3(ox, 0, oz); p.T.gameObject.SetActive(true); return p;
        }
    }
}
