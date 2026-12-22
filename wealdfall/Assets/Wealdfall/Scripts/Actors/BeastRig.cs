using UnityEngine;

namespace Wealdfall
{
    /// <summary>
    /// Joins a beast's parts and moves them: legs by gait, neck toward what it wants to bite, tail trailing.
    /// Part names double as mesh keys, so Resources/Models/raptor_skull (say, from Blender) replaces that part.
    /// </summary>
    public sealed class BeastRig
    {
        public readonly BeastSpec Spec; readonly Transform body, jaw; readonly Transform[] neck, tail; public readonly Transform Head; public readonly Gait Gait; readonly float k; readonly Vector3[] neckAt, tailAt;
        float look, nod, open, swing, sink = 1, pitch, roll, time; public Vector3 HeadAt { get; private set; } public Vector3 Chest { get; private set; }

        public BeastRig(BeastSpec b, Transform parent, string key)
        {
            Spec = b; k = b.Scale; Transform P(string part, System.Func<Sculpt> make) { var t = Art.Put(part, Art.Get(key + "_" + part, make), parent, Vector3.zero); t.localScale = Vector3.one * k; return t; }
            body = P("body", () => Beasts.Body(b)); neck = new Transform[b.NeckSegs]; tail = new Transform[b.TailSegs]; for (int i = 0; i < neck.Length; i++) { int n = i; neck[i] = P("neck" + i, () => Beasts.Neck(b, n)); } for (int i = 0; i < tail.Length; i++) { int n = i; tail[i] = P("tail" + i, () => Beasts.Tail(b, n)); }
            Head = P("skull", () => Beasts.Head(b, false)); jaw = P("jaw", () => Beasts.Head(b, true)); string[] parts = { "thigh", "shin", "meta" }; var lead = b.Legs[0]; neckAt = new Vector3[neck.Length + 1]; tailAt = new Vector3[tail.Length + 1];
            string Hind(LegSpec l) => Mathf.Abs(l.Upper - lead.Upper) + Mathf.Abs(l.Lower - lead.Lower) + Mathf.Abs(l.Thick - lead.Thick) > .01f ? "_hind" : "";
            float big = Mathf.Sqrt(Mathf.Max(.05f, k * b.Hip / 9)); Gait = new Gait(b.Legs, parent, k, Mathf.Clamp(.42f * big, .13f, .85f), 2.2f, (l, i) => Art.Get(key + "_" + parts[i] + Hind(l), () => Beasts.Bone(b, i == 0 ? l.Upper : i == 1 ? l.Lower : l.Meta, l.Thick, i)), l => Art.Get(key + "_foot" + Hind(l), () => Beasts.Foot(b, l.Thick)));
        }
        public void Snap(Vector3 at, float yaw) => Gait.Snap(at + Vector3.up * (Spec.Hip * k), yaw);

        /// <param name="aim">What the head turns to.</param> <param name="reach">-1 rears the head back, +1 thrusts it down at the aim.</param>
        /// <param name="down">0 standing, 1 lying on its belly.</param> <param name="rear">Degrees the chest lifts.</param>
        public void Tick(Vector3 at, float yaw, Vector3 vel, Vector3 aim, float reach, float gape, float lash, float down, float rear, float side, float dt)
        {
            time += dt; float e = 1 - Mathf.Exp(-7 * dt), quick = 1 - Mathf.Exp(-13 * dt); sink = Mathf.Lerp(sink, 1 - down * .62f, 1 - Mathf.Exp(-4.5f * dt)); pitch = Mathf.Lerp(pitch, -rear, e); roll = Mathf.Lerp(roll, side, 1 - Mathf.Exp(-3 * dt)); open = Mathf.Lerp(open, gape, quick); swing = Mathf.Lerp(swing, lash, quick);
            float speed = new Vector2(vel.x, vel.z).magnitude, breath = Mathf.Sin(time * 1.4f); var yawQ = Quaternion.Euler(0, yaw, 0); var tilt = Quaternion.Slerp(Quaternion.identity, Quaternion.FromToRotation(Vector3.up, Gait.Tilt == Vector3.zero ? Vector3.up : Gait.Tilt), .5f);
            var rot = tilt * yawQ * Quaternion.Euler(pitch + Mathf.Min(speed * .25f, 4), 0, roll + Mathf.Sin(time * 2.2f) * Mathf.Min(speed * .2f, 1.6f)); Vector3 hip = at + Vector3.up * (Spec.Hip * k * sink + breath * .06f * k); body.position = hip; body.rotation = rot; Chest = hip + rot * new Vector3(0, 0, Spec.Length * .4f * k); Gait.Tick(hip, rot, yaw, vel, dt, 0);

            // neck: share the turn toward the aim between the joints
            Vector3 p = hip + rot * (Spec.NeckRoot * k); Vector3 d = Quaternion.Inverse(rot) * (aim - p); float wantLook = Mathf.Clamp(Mathf.Atan2(d.x, d.z) * Mathf.Rad2Deg, -75, 75), flat = Mathf.Sqrt(d.x * d.x + d.z * d.z), wantNod = -Mathf.Atan2(d.y, Mathf.Max(flat, 2 * k)) * Mathf.Rad2Deg;
            float rest = Spec.NeckPitch, n0 = reach >= 0 ? Mathf.Lerp(rest, Mathf.Clamp(wantNod + 6, -30, 62), reach) : rest + reach * 26; n0 = Mathf.Lerp(n0, 24, down * .8f); look = Mathf.Lerp(look, down > .5f ? 12 : wantLook, reach > .3f ? quick : e); nod = Mathf.Lerp(nod, n0, reach > .1f ? quick : e);
            float len = Spec.NeckLen / neck.Length * k; for (int i = 0; i < neck.Length; i++) { float t = (i + 1f) / neck.Length; var q = rot * Quaternion.Euler(Mathf.Lerp(nod, nod * .55f, t * (1 - Mathf.Max(0, reach))) + breath * .8f, look * t * .9f + Mathf.Sin(time * .9f - i * .4f) * 1.6f, 0); neck[i].position = p; neck[i].rotation = q; p += q * new Vector3(0, 0, len); }
            var hq = rot * Quaternion.Euler(Mathf.Clamp(Mathf.Lerp(8, wantNod, .55f + reach * .3f) - (reach < 0 ? 24 : 0), -40, 58) * (1 - down) + down * 8, look, roll * -.4f); Head.position = jaw.position = p; Head.rotation = hq; jaw.rotation = hq * Quaternion.Euler(4 + open * 34, 0, 0); HeadAt = p + hq * new Vector3(0, 0, Spec.Head * .5f * k);
            // tail: a lazy wave, or a whip
            p = hip + rot * (Spec.TailRoot * k); len = Spec.TailLen / tail.Length * k; var tq = rot * Quaternion.Euler(-3 + down * -6, 0, 0); for (int i = 0; i < tail.Length; i++) { float t = i / (float)tail.Length; tq *= Quaternion.Euler(t < .5f ? 1.2f : -2.4f, Mathf.Sin(time * 1.6f - i * .55f) * (2.2f + speed * .12f) + swing * 95 / tail.Length, 0); tail[i].position = p; tail[i].rotation = tq; p += tq * new Vector3(0, 0, -len); float g = Land.Height(p.x, p.z) + .4f * k; if (p.y < g) p.y = g; }
        }
    }
}
