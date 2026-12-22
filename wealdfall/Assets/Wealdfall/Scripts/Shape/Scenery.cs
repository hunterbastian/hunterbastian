using System;
using System.Collections.Generic;
using UnityEngine;

namespace Wealdfall
{
    public struct Placed { public Vector3 P; public float Yaw, Scale; public int Kind, Seed; }

    /// <summary>Where everything stands. Seeded, so every player in a shared march sees the same trees.</summary>
    public static class Scenery
    {
        static float D(float x, float z, float cx, float cz) { x -= cx; z -= cz; return (float)Math.Sqrt(x * x + z * z); }
        static bool Clear(float x, float z, float pad)
        {
            foreach (var s in Land.Sites) if (D(x, z, s.X, s.Z) < s.Radius + pad) return false;
            foreach (var s in Land.Arenas) if (D(x, z, s.X, s.Z) < s.Radius + pad) return false;
            return Land.RoadDist(x, z) > 7 && Land.Height(x, z) > 2.5f && Land.Normal(x, z).y > .84f;
        }

        public static List<Placed> Trees()
        {
            var o = new List<Placed>(); var r = new System.Random(11);
            for (int i = 0; i < 9000 && o.Count < 1000; i++)
            {
                float x = (float)r.NextDouble() * 1180 - 590, z = (float)r.NextDouble() * 1180 - 590, far = D(x, z, 0, 0);
                // open meadow with copses; thick wood round Gallowswood and up the foothills
                float wood = Land.Noise(x / 85 + 3, z / 85 + 9), gallows = Land.Smooth(150, 60, D(x, z, 170, 400)), hills = Land.Smooth(470, 580, far);
                if (far > 590 || wood + gallows * .9f + hills * .7f < .34f + (float)r.NextDouble() * .3f || !Clear(x, z, 8)) continue;
                int kind = gallows > .35f ? (r.Next(3) == 0 ? 3 : 6 + r.Next(2)) : hills > .3f ? 4 + r.Next(2) : r.Next(4);
                o.Add(new Placed { P = Land.On(x, z, -.2f), Yaw = r.Next(360), Scale = .85f + (float)r.NextDouble() * .6f, Kind = kind, Seed = i });
            }
            return o;
        }

        public static List<Placed> Ruins()
        {
            var o = new List<Placed>(); void Add(int kind, float x, float z, float yaw, float scale = 1, float sink = 0) => o.Add(new Placed { Kind = kind, P = Land.On(x, z, -sink), Yaw = yaw, Scale = scale, Seed = o.Count });
            Add(0, 0, 8, 0);                                                             // the abbey itself
            Add(2, 48, -34, 60); Add(2, -52, 20, 95); Add(1, 52, 38, 0, 1.2f);
            Add(1, 352, 176, 40, 1.4f); Add(2, 306, 172, 20); Add(2, 356, 126, 120);
            Add(1, -128, 62, 10); Add(2, -160, 6, 160);
            Add(4, 40, -352, 150); Add(4, 98, -360, 200); Add(4, 108, -312, 260); Add(4, 34, -300, 60); Add(3, 70, -372, 0, 1.2f);
            Add(3, 250, -190, 20); Add(3, -430, 230, 0, 1.1f); Add(3, 190, 250, 40, .8f);
            for (int i = 0; i < 3; i++) { double a = i * 2.1 + .5; Add(2, 440 + (float)Math.Cos(a) * 78, -120 + (float)Math.Sin(a) * 78, (float)(-a * 57.3), 1.5f); Add(1, -120 + (float)Math.Cos(a) * 80, 420 + (float)Math.Sin(a) * 80, i * 50, 1.1f); }
            for (int i = 0; i < 5; i++) { double a = i * 1.25 + .3; Add(4, -170 + (float)Math.Cos(a) * 96, -450 + (float)Math.Sin(a) * 96, (float)(-a * 57.3 - 90), 1.2f); }
            for (int i = -4; i <= 5; i++) if (i != 0 && i != 3) Add(5, 210 + i * 34, 300 - i * 46, 53, 1, 3); // the broken aqueduct, seen from everywhere
            var r = new System.Random(5);
            for (int i = 0; i < 400 && o.Count < 64; i++) { float x = (float)r.NextDouble() * 1000 - 500, z = (float)r.NextDouble() * 1000 - 500; if (D(x, z, 0, 0) < 110 || !Clear(x, z, 40)) continue; Add(r.Next(3) == 0 ? 1 : 2, x, z, r.Next(360), .8f + (float)r.NextDouble() * .5f); }
            return o;
        }
        /// <summary>Remnants of the war against the giants. Kind matches Models.Grim.</summary>
        public static List<Placed> Remnants()
        {
            var o = new List<Placed>(); void Add(int kind, float x, float z, float yaw, float scale = 1) => o.Add(new Placed { Kind = kind, P = Land.On(x, z, -.2f), Yaw = yaw, Scale = scale, Seed = o.Count });
            Add(0, 205, -40, 35, 1.5f); Add(0, -70, -215, 120, 1.2f); Add(0, -300, 330, 260, 1.7f); Add(0, 330, 360, 80, 1.3f); Add(0, 330, -330, 10, 1.4f); Add(0, -400, -170, 190, 1.2f);
            for (int i = 0; i < 6; i++) { double a = i * 1.05 + .2; Add(1, (float)Math.Cos(a) * 82, (float)Math.Sin(a) * 82, (float)(90 - a * 57.3)); }
            foreach (var s in Land.Arenas) for (int i = 0; i < 5; i++) { double a = i * 1.257 + s.X; float r = s.Radius * .98f; Add(i % 2 == 0 ? 1 : 4, s.X + (float)Math.Cos(a) * r, s.Z + (float)Math.Sin(a) * r, (float)(-90 - a * 57.3), 1.2f); }
            foreach (var s in Land.Sites) for (int i = 0; i < 4; i++) { double a = i * 1.571 + .6; float r = Math.Min(s.Radius * .5f, 17); Add(3, s.X + (float)Math.Cos(a) * r, s.Z + (float)Math.Sin(a) * r - (s.X == 0 ? 36 : 0), i * 40, 1.1f); }
            var g = new System.Random(77); int tries = 0;
            while (o.Count < 95 && tries++ < 2000) { int k = Land.Sites.Length > 0 ? 1 + g.Next(Land.Sites.Length - 1) : 1; float t = .22f + (float)g.NextDouble() * .62f, x = Land.Sites[k].X * t + g.Next(-26, 26), z = Land.Sites[k].Z * t + g.Next(-26, 26); if (Clear(x, z, 4)) Add(g.Next(3) == 0 ? 2 : g.Next(2) == 0 ? 4 : 1, x, z, g.Next(360), .9f + (float)g.NextDouble() * .3f); }
            return o;
        }
        public static List<Placed> Boulders()
        {
            var o = new List<Placed>(); var r = new System.Random(8);
            for (int i = 0; i < 3000 && o.Count < 260; i++) { float x = (float)r.NextDouble() * 1160 - 580, z = (float)r.NextDouble() * 1160 - 580; if (D(x, z, 0, 0) < 585 && Clear(x, z, 0)) o.Add(new Placed { P = Land.On(x, z), Yaw = r.Next(360), Scale = .4f + (float)Math.Pow(r.NextDouble(), 3) * 2.4f, Kind = r.Next(3), Seed = i }); }
            return o;
        }
        /// <summary>Gathering spots. Kind: 0 timber, 1 iron, 2 relic-bloom.</summary>
        public static List<Placed> Resources()
        {
            var o = new List<Placed>(); var r = new System.Random(21);
            for (int i = 0; i < 6000 && o.Count < 110; i++)
            {
                float x = (float)r.NextDouble() * 1100 - 550, z = (float)r.NextDouble() * 1100 - 550, far = D(x, z, 0, 0); if (far > 565 || far < 70 || !Clear(x, z, -6)) continue;
                int kind = o.Count % 5 < 2 ? 0 : o.Count % 5 < 4 ? 1 : 2; bool near = false; foreach (var q in o) if (D(x, z, q.P.x, q.P.z) < 26) { near = true; break; }
                if (!near) o.Add(new Placed { P = Land.On(x, z), Yaw = r.Next(360), Scale = 1.15f, Kind = kind, Seed = i });
            }
            return o;
        }
        /// <summary>Foe camps. Kind: 0 barrow-wights, 1 carrion runners, 2 mixed. Seed holds the count.</summary>
        public static readonly Placed[] Camps =
        {
            Camp(0, 110, -110, 2), Camp(1, 150, 60, 3), Camp(0, -110, -130, 3), Camp(1, -90, 180, 3), Camp(0, 52, -340, 4), Camp(0, 92, -318, 3), Camp(2, 236, -200, 4),
            Camp(1, 300, 300, 4), Camp(2, 180, 380, 4), Camp(0, 130, 430, 3), Camp(1, -420, 210, 4), Camp(2, -300, -230, 4), Camp(1, -40, -500, 4), Camp(0, 420, 60, 3), Camp(1, 40, 300, 3),
        };
        static Placed Camp(int kind, float x, float z, int count) => new Placed { Kind = kind, P = new Vector3(x, 0, z), Seed = count };
    }
}
