using System;
using UnityEngine;

namespace Wealdfall
{
    /// <summary>
    /// Walks any set of legs. Feet stay planted in the world until they fall too far behind, then step in
    /// turn; two-bone IK joins them to the body. No animation clips are involved.
    /// </summary>
    public sealed class Gait
    {
        sealed class Leg { public LegSpec S; public Transform A, B, M, F; public Vector3 At, From, To; public float T = 1; public Vector3 Up = Vector3.up; }
        readonly Leg[] legs; readonly float k, stepTime, stepHigh; int turn = -1;
        public Vector3 Tilt = Vector3.up; public float Ground; public Action<Vector3> OnStep;

        public Gait(LegSpec[] specs, Transform parent, float scale, float stepTime, float stepHigh, Func<LegSpec, int, Mesh> bone, Func<LegSpec, Mesh> foot)
        {
            k = scale; this.stepTime = stepTime; this.stepHigh = stepHigh; legs = new Leg[specs.Length];
            for (int i = 0; i < legs.Length; i++)
            {
                var s = specs[i]; var l = legs[i] = new Leg { S = s }; Transform P(Mesh m) { var t = Art.Put("Leg", m, parent, Vector3.zero); t.localScale = Vector3.one * k; return t; }
                l.A = P(bone(s, 0)); l.B = P(bone(s, 1)); if (s.Meta > 0) l.M = P(bone(s, 2)); l.F = P(foot(s));
            }
        }
        Vector3 Rest(Leg l, Vector3 body, Quaternion yaw) { Vector3 p = body + yaw * (l.S.Rest * k); p.y = Mathf.Max(Land.Height(p.x, p.z), Land.Water - 3.5f); return p; }
        public void Snap(Vector3 body, float yaw) { var q = Quaternion.Euler(0, yaw, 0); foreach (var l in legs) { l.At = l.To = l.From = Rest(l, body, q); l.T = 1; } }

        /// <param name="body">Where the body's origin (hip line) is now.</param>
        /// <param name="aloft">0 on the ground, 1 fully airborne: feet leave the grass and trail.</param>
        public void Tick(Vector3 body, Quaternion rot, float yaw, Vector3 vel, float dt, float aloft, float splay = 1)
        {
            var q = Quaternion.Euler(0, yaw, 0); float speed = new Vector2(vel.x, vel.z).magnitude, reach = (.55f + speed * stepTime * .75f / Mathf.Max(k, .1f)) * k, time = stepTime / Mathf.Clamp(.8f + speed / (22 * Mathf.Sqrt(k)), 1, 1.9f);
            bool any = false; foreach (var l in legs) if (l.T < 1) any = true; if (!any) turn = -1;
            float sum = 0; Vector3 n = Vector3.zero;
            if (!any && aloft <= 0) { float worst = reach; foreach (var l in legs) { float d = Actor.Flat(l.At, Rest(l, body, q)); if (d > worst) { worst = d; turn = l.S.Group; } } }
            foreach (var l in legs)
            {
                Vector3 rest = Rest(l, body, q); if ((l.At - rest).sqrMagnitude > 900 * k * k + 100) { l.At = l.To = rest; l.T = 1; }
                if (aloft > 0) { Vector3 hang = body + rot * new Vector3(l.S.Rest.x * k * splay, -(l.S.Upper + l.S.Lower) * .72f * k, (l.S.Rest.z - 1.2f) * k); l.At = Vector3.Lerp(l.At, hang, 1 - Mathf.Exp(-12 * dt)); l.To = rest; l.T = .999f; l.From = l.At; }
                else
                {
                    if (l.T >= 1 && l.S.Group == turn && Actor.Flat(l.At, rest) > reach * .3f && !Late()) { l.T = 0; l.From = l.At; }
                    if (l.T < 1)
                    {
                        l.T = Mathf.Min(1, l.T + dt / time); Vector3 to = rest + new Vector3(vel.x, 0, vel.z) * (time * .55f); to.y = Mathf.Max(Land.Height(to.x, to.z), Land.Water - 3.5f); l.To = to;
                        float e = l.T * l.T * (3 - 2 * l.T); l.At = Vector3.Lerp(l.From, l.To, e) + Vector3.up * (Mathf.Sin(l.T * Mathf.PI) * stepHigh * k * Mathf.Clamp(.55f + speed * .04f, .55f, 1.3f));
                        if (l.T >= 1) { l.At = l.To; OnStep?.Invoke(l.At); }
                    }
                }
                sum += Land.Height(rest.x, rest.z); n += Land.Normal(rest.x, rest.z);
                Vector3 hip = body + rot * (l.S.Hip * k), pole = rot * l.S.Pole, ankle = l.At + (l.S.Meta > 0 ? new Vector3(0, l.S.Meta * .86f * k, 0) - q * new Vector3(0, 0, l.S.Meta * .5f * k) : new Vector3(0, .3f * k, 0));
                Vector3 knee = Ik.Knee(hip, ankle, l.S.Upper * k, l.S.Lower * k, pole, out var end, out var bend);
                l.A.position = hip; l.A.rotation = Quaternion.LookRotation(knee - hip, bend); l.B.position = knee; l.B.rotation = Quaternion.LookRotation(end - knee, bend);
                Vector3 toe = l.At; if (l.M != null) { Vector3 d = l.At - end; l.M.position = end; l.M.rotation = Quaternion.LookRotation(d.sqrMagnitude > 1e-6f ? d : Vector3.down, bend); toe = end + d.normalized * (l.S.Meta * k); } else toe = end - new Vector3(0, .3f * k, 0);
                l.F.position = toe; l.Up = Vector3.Lerp(l.Up, l.T >= 1 ? Land.Normal(toe.x, toe.z) : Vector3.up, 1 - Mathf.Exp(-14 * dt)); l.F.rotation = Quaternion.LookRotation(Vector3.ProjectOnPlane(q * Vector3.forward, l.Up), l.Up) * Quaternion.Euler(l.T < 1 ? Mathf.Sin(l.T * Mathf.PI) * 28 : 0, 0, 0);
            }
            Ground = sum / legs.Length; Tilt = n.normalized;
            bool Late() { foreach (var o in legs) if (o.S.Group == turn && o.T < 1 && o.T > .3f) return true; return false; }
        }
        public int Tread(Vector4[] into, int n, float r) { foreach (var l in legs) if (n < into.Length && l.T >= 1) into[n++] = new Vector4(l.At.x, l.At.y, l.At.z, r); return n; }
        public Vector3 Foot(int i) => legs[i % legs.Length].At;
        public int Count => legs.Length;
    }
}
