using System.Collections.Generic;
using UnityEngine;

namespace Wealdfall
{
    /// <summary>Sparks, dust, bolts and the red markings that warn of a giant's next blow. Everything is pooled.</summary>
    public sealed class Fx : MonoBehaviour
    {
        struct Mote { public Vector3 P, V; public float Life, Span, Size, Drag, Fall; public Color C; }
        sealed class Shaft { public Transform T; public Vector3 V; public float Life, Damage, Poise, Fall, Blast; public Actor By, Seek; public bool Hostile, Slow; public WeaponKind Kind; }
        sealed class Mark { public Transform T; public Mesh M; public float Life, Span, Radius; public Vector3 At; public Quaternion Q; public float Arc, Long; public bool Ring, Set; public Color C; }

        static Fx I; const int Most = 700;
        readonly List<Mote> motes = new List<Mote>(Most); readonly List<Shaft> shafts = new List<Shaft>(); readonly Stack<Shaft>[] quiver = new Stack<Shaft>[8]; readonly List<Mark> marks = new List<Mark>(); readonly Stack<Mark> chalk = new Stack<Mark>();
        Mesh cloud; readonly Vector3[] v = new Vector3[Most * 4]; readonly Color32[] c = new Color32[Most * 4];
        const int Arcs = 40, Rows = 6;

        public static void Build()
        {
            I = new GameObject("Fx").AddComponent<Fx>(); I.cloud = new Mesh { name = "Motes" }; I.cloud.MarkDynamic(); var t = new int[Most * 6];
            for (int i = 0; i < Most; i++) { int k = i * 4, j = i * 6; t[j] = k; t[j + 1] = k + 1; t[j + 2] = k + 2; t[j + 3] = k; t[j + 4] = k + 2; t[j + 5] = k + 3; }
            I.cloud.vertices = I.v; I.cloud.colors32 = I.c; I.cloud.triangles = t; I.cloud.bounds = new Bounds(Vector3.zero, Vector3.one * 5000);
            Art.Put("Motes", I.cloud, I.transform, Vector3.zero, Art.Glow, false);
        }
        static float R(float a, float b) => Random.Range(a, b);

        public static void Burst(Vector3 at, int n, Color c, float speed, float size, float life = .7f, float fall = 9, float up = .5f)
        {
            if (I == null) return; if (Quality.Tier == 0) n = (n + 1) / 2;
            for (int i = 0; i < n && I.motes.Count < Most; i++) { Vector3 d = Random.onUnitSphere; d.y = Mathf.Abs(d.y) * up + d.y * (1 - up); I.motes.Add(new Mote { P = at + d * size, V = d * R(.3f, 1) * speed, Life = life * R(.6f, 1.2f), Span = life, Size = size * R(.6f, 1.3f), Drag = 1.6f, Fall = fall, C = c }); }
        }
        public static void Sparks(Vector3 at, float k = 1) => Burst(at, (int)(12 * k), new Color(1, .62f, .22f, .9f), 9 * k, .05f * (1 + k * .4f), .5f, 14);
        public static void Rune(Vector3 at, float k = 1) => Burst(at, (int)(14 * k), new Color(.35f, .95f, .75f, .8f), 5 * k, .07f, .9f, -1);
        public static void Blood(Vector3 at, float k = 1) => Burst(at, (int)(12 * k), new Color(.55f, .05f, .02f, .9f), 6 * k, .08f * (1 + k * .5f), .7f, 16);
        public static void Dust(Vector3 at, float k = 1) => Burst(at + Vector3.up * .3f, (int)(5 + 7 * k), new Color(.30f, .27f, .21f, .16f), 3.2f * k, .5f * k, 1.4f, -.3f, .8f);
        /// <summary>Embers drifting up from fires near the camera.</summary>
        public static void Ember(Vector3 at) => Burst(at, 1, new Color(1, .5f, .15f, .8f), .8f, .05f, 2f, -1.6f, 1);

        /// <summary>Looses a bolt, stone, hook or shard that is lofted to land on the mark.</summary>
        public static void Shot(WeaponKind kind, Vector3 from, Vector3 at, float damage, float poise, Actor by, Actor seek = null, bool hostile = false, float size = 1)
        {
            var w = Models.Weapons[(int)kind]; var pool = I.quiver[(int)kind] ?? (I.quiver[(int)kind] = new Stack<Shaft>());
            var s = pool.Count > 0 ? pool.Pop() : new Shaft { Kind = kind, T = Art.Put("Shot", Art.Get("shot" + kind, () => Models.Shot(kind)), I.transform, Vector3.zero) };
            Vector3 d = at - from; float time = Mathf.Max(.02f, d.magnitude / w.Speed); s.Fall = kind == WeaponKind.Runelamp ? 0 : w.Drop > 0 ? w.Drop : 9; s.V = d / time + Vector3.up * (time * s.Fall * .5f);
            if (kind == WeaponKind.Runelamp) s.V = (d.normalized + Vector3.up * .7f + Random.insideUnitSphere * .35f).normalized * w.Speed;
            s.T.position = from; s.T.localScale = Vector3.one * size; s.T.rotation = Quaternion.LookRotation(s.V); s.T.gameObject.SetActive(true);
            s.Life = 5; s.Damage = damage; s.Poise = poise; s.By = by; s.Hostile = hostile; s.Seek = seek; s.Blast = w.Blast * size; s.Slow = kind == WeaponKind.Gravehook; I.shafts.Add(s);
        }
        /// <summary>A tongue of ember from a cinderspout or a longship's prow.</summary>
        public static void Flame(Vector3 from, Vector3 dir, float reach, float size)
        {
            if (I == null) return; int n = Quality.Tier == 0 ? 2 : 5;
            for (int i = 0; i < n && I.motes.Count < Most; i++) I.motes.Add(new Mote { P = from + Random.insideUnitSphere * size * .3f, V = (dir + Random.insideUnitSphere * .16f) * (reach * R(1.3f, 1.9f)), Life = R(.4f, .7f), Span = .7f, Size = size * R(.4f, .9f), Drag = 1.1f, Fall = -2, C = new Color(1, R(.3f, .6f), .12f, .55f) });
        }

        /// <summary>A wedge or full circle painted on the ground that fills as the blow comes down.</summary>
        public static void Warn(Vector3 at, float yaw, float arc, float radius, float time) => I.Paint(at, yaw, arc, radius, 0, time, false, new Color(1, .16f, .05f));
        public static void Lane(Vector3 at, float yaw, float width, float length, float time) => I.Paint(at, yaw, width, 0, length, time, false, new Color(1, .16f, .05f));
        /// <summary>A shockwave racing outwards.</summary>
        public static void Ring(Vector3 at, float radius, float time, Color c) => I.Paint(at, 0, 360, radius, 0, time, true, c);
        public static void Clear() { if (I == null) return; foreach (var m in I.marks) { m.T.gameObject.SetActive(false); I.chalk.Push(m); } I.marks.Clear(); foreach (var s in I.shafts) { I.Spend(s); } I.shafts.Clear(); }

        void Paint(Vector3 at, float yaw, float arc, float radius, float length, float time, bool ring, Color col)
        {
            Mark m; if (chalk.Count > 0) m = chalk.Pop(); else { m = new Mark { M = new Mesh { name = "Mark" } }; m.M.MarkDynamic(); m.T = Art.Put("Mark", m.M, transform, Vector3.zero, Art.Glow, false); }
            m.At = at; m.Q = Quaternion.Euler(0, yaw, 0); m.Arc = arc; m.Radius = radius; m.Long = length; m.Life = 0; m.Span = Mathf.Max(.05f, time); m.Ring = ring; m.C = col; m.Set = false; m.T.gameObject.SetActive(true); marks.Add(m);
        }
        static readonly Vector3[] mv = new Vector3[(Arcs + 1) * (Rows + 1)]; static readonly Color[] mc = new Color[mv.Length]; static int[] mt;
        void Draw(Mark m)
        {
            if (mt == null) { mt = new int[Arcs * Rows * 6]; int j = 0; for (int r = 0; r < Rows; r++) for (int a = 0; a < Arcs; a++) { int p = r * (Arcs + 1) + a; mt[j++] = p; mt[j++] = p + Arcs + 1; mt[j++] = p + 1; mt[j++] = p + 1; mt[j++] = p + Arcs + 1; mt[j++] = p + Arcs + 2; } }
            float k = Mathf.Clamp01(m.Life / m.Span);
            for (int r = 0, i = 0; r <= Rows; r++) for (int a = 0; a <= Arcs; a++, i++)
            {
                float f = r / (float)Rows, g = a / (float)Arcs; Vector3 p;
                if (m.Long > 0) p = new Vector3((g - .5f) * m.Arc, 0, f * m.Long);
                else { float rad = m.Ring ? Mathf.Max(0, m.Radius * k + (f - 1) * 3.2f) : f * m.Radius, an = (g - .5f) * m.Arc * Mathf.Deg2Rad; p = new Vector3(Mathf.Sin(an) * rad, 0, Mathf.Cos(an) * rad); }
                p = m.At + m.Q * p; p.y = Land.Height(p.x, p.z) + .25f + (m.Ring ? Mathf.Sin(f * Mathf.PI) * 1.1f : 0); mv[i] = p;
                float edge = m.Long > 0 ? Mathf.Max(f > .99f ? 1 : 0, Mathf.Abs(g - .5f) > .47f ? 1 : 0) : f > .99f ? 1 : 0, fill = f <= k ? .30f : .09f;
                float alpha = m.Ring ? Mathf.Sin(f * Mathf.PI) * (1 - k * .7f) * .8f : (fill + edge * .5f) * Mathf.Clamp01(m.Life * 8); mc[i] = new Color(m.C.r, m.C.g, m.C.b, alpha);
            }
            m.M.Clear(); m.M.vertices = mv; m.M.colors = mc; m.M.triangles = mt; m.M.RecalculateBounds();
        }

        void Update()
        {
            float dt = Time.deltaTime;
            for (int i = marks.Count - 1; i >= 0; i--) { var m = marks[i]; m.Life += dt; if (m.Life > m.Span) { m.T.gameObject.SetActive(false); chalk.Push(m); marks.RemoveAt(i); } else Draw(m); }
            for (int i = shafts.Count - 1; i >= 0; i--) if (!Fly(shafts[i], dt)) { Spend(shafts[i]); shafts.RemoveAt(i); }
            var cam = Camera.main; if (cam == null) return; Vector3 rx = cam.transform.right, uy = cam.transform.up; int n = 0;
            for (int i = motes.Count - 1; i >= 0; i--)
            {
                var m = motes[i]; m.Life -= dt; if (m.Life <= 0) { motes[i] = motes[motes.Count - 1]; motes.RemoveAt(motes.Count - 1); continue; }
                m.V.y -= m.Fall * dt; m.V *= Mathf.Max(0, 1 - m.Drag * dt); m.P += m.V * dt; motes[i] = m;
            }
            foreach (var m in motes)
            {
                float a = Mathf.Clamp01(m.Life / m.Span); Vector3 x = rx * m.Size, y = uy * m.Size; int k = n++ * 4; Color q = m.C; q.a *= a;
                v[k] = m.P - x; v[k + 1] = m.P + y; v[k + 2] = m.P + x; v[k + 3] = m.P - y; c[k] = c[k + 1] = c[k + 2] = c[k + 3] = q;
            }
            for (int k = n * 4; k < last * 4; k++) v[k] = Vector3.zero;
            last = n; cloud.vertices = v; cloud.colors32 = c;
        }
        int last;

        void Spend(Shaft s) { s.T.gameObject.SetActive(false); s.By = s.Seek = null; quiver[(int)s.Kind].Push(s); }

        bool Fly(Shaft s, float dt)
        {
            s.Life -= dt; if (s.Life < 0) return false;
            Vector3 a = s.T.position;
            if (s.Seek != null && s.Seek.Open) { Vector3 to = (s.Seek.Centre - a).normalized * s.V.magnitude; s.V = Vector3.RotateTowards(s.V, to, dt * (2.5f + (5 - s.Life) * 13), 0); }
            s.V.y -= s.Fall * dt; Vector3 b = a + s.V * dt; Actor hit = null; Vector3 at = b; float best = float.MaxValue;
            foreach (var x in Actor.All) if (x.Open && x.Foe != s.Hostile && x != s.By && x.Struck(a, b, s.Seek != null ? .9f : .35f, out Vector3 p)) { float d = (p - a).sqrMagnitude; if (d < best) { best = d; hit = x; at = p; } }
            bool earth = hit == null && b.y < Land.Height(b.x, b.z); if (hit == null && !earth) { s.T.position = b; s.T.rotation = Quaternion.LookRotation(s.V); return true; }
            var blow = new Strike { Damage = s.Damage, Poise = s.Poise, At = at, From = a, By = s.By, Bolt = true, Slow = s.Slow };
            if (hit != null) hit.Hit(blow);
            if (s.Blast > 0) { blow.Damage *= .5f; blow.Poise = 0; if (hit == null) Actor.Area(at, 0, 360, s.Blast, !s.Hostile, blow); Dust(at, 1.6f); Sound.Play("stomp", at, .5f, 1.3f); } else if (earth) Dust(b, .5f);
            return false;
        }
    }
}
