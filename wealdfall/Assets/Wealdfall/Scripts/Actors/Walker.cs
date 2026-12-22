using System.Collections.Generic;
using UnityEngine;

namespace Wealdfall
{
    /// <summary>A war-walker: legs, a deck, and whatever weapons have been bolted to its mounts. Driven by the player, a pilgrim or the network.</summary>
    public sealed class Walker : Actor
    {
        sealed class Arm { public WeaponKind Kind; public Transform Base, Head; public Vector3 At; public float Face, Cool, Kick; public int Mount; }
        public WalkerSpec Spec; public WalkerKind Kind; public int Hue; public float Speed, Rune = 100, Might = 1, Ward; public bool Mine, Ghost, Guarding, Manned;
        public Actor Driver; public float SkillCool, Mending; public WeaponKind[] Arms; public bool Wrecked => Hp <= 0;
        readonly List<Arm> arms = new List<Arm>(); Transform body; Transform[] wheels; float roll, wind; Gait gait; Vector3 vel, dash; float want, lift, rise, dashTime, sink = 1, lean, trample, fire; bool aloft, slam; int volley;
        public const float SkillCost = 50, LeapCost = 25, RamCost = 30, SkillWait = 18;
        public Transform Deck => body; public Vector3 Helm => body.TransformPoint(Spec.Helm); public bool Aloft => aloft; public bool Ramming => dashTime > 0;
        public override Vector3 Centre => transform.position + Vector3.up * Spec.Clearance;
        public override bool Open => Alive && !Ghost;

        public static Walker Make(WalkerKind kind, int hue, WeaponKind[] fit, Vector3 at, float yaw, bool ghost = false)
        {
            var w = new GameObject("Walker").AddComponent<Walker>(); w.Spec = Models.Walkers[(int)kind]; w.Kind = kind; w.Hue = hue; w.Ghost = ghost; w.Title = w.Spec.Name;
            w.Max = w.Hp = w.Spec.Hp; w.Radius = w.Spec.Radius; w.Tall = w.Spec.Height; w.Yaw = yaw; w.transform.position = Land.On(at);
            string key = "walker" + (int)kind; w.body = Art.Put("Hull", Art.Get(key + "_" + hue, () => Models.WalkerBody(kind, Models.Heraldry[hue])), w.transform, new Vector3(0, w.Spec.Clearance, 0));
            w.wheels = new Transform[w.Spec.Wheels.Length]; for (int i = 0; i < w.wheels.Length; i++) { var q = w.Spec.Wheels[i]; w.wheels[i] = Art.Put("Wheel", q.Sail ? Art.Get($"rotor{q.R}_{hue}", () => Models.Rotor(q.R, Models.Heraldry[hue])) : Art.Get("gear" + q.R, () => Models.Gear(q.R)), w.body, q.At); }
            float big = Mathf.Sqrt(w.Spec.Clearance / 8);
            w.gait = new Gait(w.Spec.Legs, w.transform, 1, .34f * big, 1.5f * big, (l, i) => Art.Get($"{key}_{(i == 0 ? "thigh" : "shin")}", () => Models.WoodBone(i == 0 ? l.Upper : l.Lower, l.Thick, i == 1)), l => Art.Get(key + "_foot", () => Models.WoodFoot(l.Thick)));
            w.gait.OnStep = p => { Sound.Play("step_wood", p, Mathf.Clamp(.35f * big, .2f, 1), 1.15f / big); Fx.Dust(p, .4f * big); if (big > 1.3f) CameraRig.Shake(.18f * big, p); };
            w.Refit(fit); w.gait.Snap(w.transform.position + Vector3.up * w.Spec.Clearance, yaw); w.Pose(0); return w;
        }

        /// <summary>Bolts a set of weapons to the mounts, first entry at the prow. Missing entries leave a mount empty.</summary>
        public void Refit(WeaponKind[] fit)
        {
            foreach (var a in arms) { Destroy(a.Base.gameObject); Destroy(a.Head.gameObject); } arms.Clear(); Arms = new WeaponKind[Spec.Mounts.Length];
            for (int i = 0; i < Arms.Length; i++)
            {
                var k = fit != null && i < fit.Length ? fit[i] : WeaponKind.None; Arms[i] = k; if (k == WeaponKind.None) continue;
                Vector3 m = Spec.Mounts[i]; var a = new Arm { Kind = k, At = m + Vector3.up * (Models.Weapons[(int)k].Pivot * Spec.MountScale), Cool = i * .12f, Mount = i };
                a.Face = Mathf.Abs(m.x) > .1f ? Mathf.Sign(m.x) * 35 : m.z < 0 ? 180 : 0;
                a.Base = Art.Put("Stand", Art.Get("stand" + k, () => Models.WeaponBase(k)), body, m); a.Head = Art.Put("Weapon", Art.Get("weapon" + k, () => Models.WeaponHead(k)), body, a.At);
                a.Base.localScale = a.Head.localScale = Vector3.one * Spec.MountScale; a.Head.localRotation = Quaternion.Euler(0, a.Face, 0); arms.Add(a);
            }
            Skin();
        }
        /// <summary>0 ready, 1 just fired.</summary>
        public float CoolOf(int mount) { foreach (var a in arms) if (a.Mount == mount) return Mathf.Clamp01(a.Cool / Models.Weapons[(int)a.Kind].Delay); return 0; }
        /// <summary>Share of a weapon's listed damage each mount deals. Big hulls hit harder in total, but not mount for mount times seven.</summary>
        public float Bite => Spec.MountScale / Mathf.Sqrt(Spec.Mounts.Length) * Might;

        // ---------------------------------------------------------------- driving
        public void Drive(Vector3 wish, bool sprint, float dt)
        {
            want = 0; if (Wrecked || Mending > 0) return; float m = Mathf.Min(1, wish.magnitude); if (m < .05f) return;
            float off = Mathf.DeltaAngle(Yaw, Mathf.Atan2(wish.x, wish.z) * Mathf.Rad2Deg), turn = Spec.Turn * (dashTime > 0 ? .3f : 1) * dt; Yaw += Mathf.Clamp(off, -turn, turn); lean = Mathf.Lerp(lean, Mathf.Clamp(off, -40, 40), 1 - Mathf.Exp(-3 * dt));
            want = Spec.Speed * m * Mathf.Clamp01(1.15f - Mathf.Abs(off) / 130); if (Guarding) want *= .55f;
            if (sprint && !Guarding && Rune > 1) { want *= 1.45f; Rune -= 16 * dt; }
        }
        public bool Leap() { if (aloft || Wrecked || Rune < LeapCost) return false; Rune -= LeapCost; aloft = true; rise = 9 + Spec.Clearance * .55f; Sound.Play("leap", transform.position); Fx.Dust(transform.position, 1.5f); return true; }
        public bool Ram() { if (aloft || dashTime > 0 || Wrecked || Rune < RamCost) return false; Rune -= RamCost; dashTime = .75f; dash = Fore * (Spec.Speed * 1.5f + 12); volley = 0; Sound.Play("ram", transform.position); return true; }

        /// <summary>Aims every weapon that can bear, and fires those that are ready.</summary>
        public void Aim(Vector3 at, Actor seek, bool firing, float dt)
        {
            foreach (var a in arms)
            {
                a.Cool -= dt; a.Kick = Mathf.Max(0, a.Kick - dt * 3); if (Wrecked) continue; Vector3 d = body.InverseTransformPoint(at) - a.At; float yaw = Mathf.Atan2(d.x, d.z) * Mathf.Rad2Deg, flat = Mathf.Sqrt(d.x * d.x + d.z * d.z), off = Mathf.DeltaAngle(a.Face, yaw); bool bears = Mathf.Abs(off) < 118;
                float pitch = bears ? Mathf.Clamp(-Mathf.Atan2(d.y, flat) * Mathf.Rad2Deg - (a.Kind == WeaponKind.Mangonel ? 14 : 2), -50, 66) : -4;
                a.Head.localRotation = Quaternion.Slerp(a.Head.localRotation, Quaternion.Euler(pitch, bears ? yaw : a.Face, 0), 1 - Mathf.Exp(-9 * dt)); a.Head.localPosition = a.At - a.Head.localRotation * Vector3.forward * (a.Kick * .35f * Spec.MountScale);
                if (firing && bears && a.Cool <= 0) Loose(a, at, seek);
            }
        }
        void Loose(Arm a, Vector3 at, Actor seek)
        {
            var w = Models.Weapons[(int)a.Kind]; Vector3 dir = a.Head.forward, from = a.Head.position + dir * (w.Muzzle * Spec.MountScale); a.Cool = w.Delay; a.Kick = 1; float dmg = Ghost ? 0 : w.Damage * Bite, poise = Ghost ? 0 : w.Poise * Bite;
            if (a.Kind == WeaponKind.Cinderspout)
            {
                float reach = w.Range * Mathf.Sqrt(Spec.MountScale); Fx.Flame(from, dir, reach, .8f * Spec.MountScale); a.Kick = .15f; if (fire <= 0) { Sound.Play("trample", from, .3f, 1.7f); fire = .5f; }
                if (!Ghost) foreach (var x in Nearby(from, reach)) if (x.Struck(from, from + dir * reach, 2.2f * Spec.MountScale, out var p)) x.Hit(new Strike { Damage = dmg, Poise = poise, At = p, From = from, By = this });
                return;
            }
            Vector3 aim = at; float far = (at - from).magnitude, range = w.Range * Mathf.Sqrt(Spec.MountScale); if (far > range) aim = from + (at - from) * (range / far);
            Fx.Shot(a.Kind, from, aim, dmg, poise, this, a.Kind == WeaponKind.Runelamp ? seek : null, Foe, Spec.MountScale); Sound.Play("ballista", from, a.Kind == WeaponKind.Mangonel ? .9f : .6f, a.Kind == WeaponKind.Mangonel ? .6f : a.Kind == WeaponKind.Runelamp ? 1.6f : 1 / Mathf.Sqrt(Spec.MountScale));
        }
        static readonly List<Actor> near = new List<Actor>();
        List<Actor> Nearby(Vector3 p, float r) { near.Clear(); foreach (var a in All) if (a.Foe != Foe && a.Open && a.Near(p) < r) near.Add(a); return near; }

        // ---------------------------------------------------------------- skills
        public bool Skill(Vector3 at, Actor seek)
        {
            if (Wrecked || aloft || SkillCool > 0 || Rune < SkillCost) return false; Rune -= SkillCost; SkillCool = SkillWait; Vector3 p = transform.position;
            switch (Kind)
            {
                case WalkerKind.Rook: { var f = Nearby(p, 75); f.RemoveAll(x => Mathf.Abs(Mathf.DeltaAngle(Heading(p, at), Heading(p, x.transform.position))) > 80); for (int i = 0; i < 9; i++) { var t = seek ?? (f.Count > 0 ? f[i % f.Count] : null); Fx.Shot(WeaponKind.Runelamp, body.position + body.right * ((i - 4) * .4f) + Vector3.up * 2, t != null ? t.Centre : at, 26 * Might, 7, this, t); } Sound.Play("toll", p, .6f, 1.8f); break; }
                case WalkerKind.Palfrey: aloft = slam = true; rise = 13; Sound.Play("leap", p); break;
                case WalkerKind.Steeple: Pulse(48, 60, 95); Sound.Play("toll", p); break;
                case WalkerKind.Bastion: volley = 3; break;
                case WalkerKind.Wyrmkeel: breath = 2.4f; Sound.Play("roar_vharn", p, .7f, .8f); break;
                default: Pulse(42, 190, 130); Sound.Play("stomp", p); CameraRig.Shake(1, p); break;
            }
            return true;
        }
        float breath, breathTick;
        void Pulse(float radius, float damage, float poise)
        {
            Fx.Ring(transform.position, radius, .7f, new Color(.4f, 1, .8f)); Fx.Rune(body.position, 4); CameraRig.Shake(.6f, transform.position);
            if (!Ghost) Area(transform.position, 0, 360, radius, !Foe, new Strike { Damage = damage * Might, Poise = poise, From = transform.position, By = this, Heavy = true });
        }

        // ---------------------------------------------------------------- body
        public void Step(float dt, Vector3 aim, Actor seek)
        {
            Glint(dt); Ward = Mathf.MoveTowards(Ward, Guarding && Rune > 0 && !Wrecked ? 1 : 0, dt * 6); if (Guarding && Rune > 0) Rune -= 7 * dt; else if (!Wrecked) Rune = Mathf.Min(100, Rune + 12 * dt);
            Rune = Mathf.Max(0, Rune); SkillCool = Mathf.Max(0, SkillCool - dt); slow = Mathf.Max(0, slow - dt); fire -= dt; trample -= dt;
            if (volley > 0 && (volleyWait -= dt) <= 0) { volley--; volleyWait = .28f; foreach (var a in arms) { float c = a.Cool; Loose(a, aim, seek); a.Cool = Mathf.Max(0, c); } }
            if (breath > 0) { breath -= dt; Vector3 m = body.TransformPoint(0, 18.6f, 23.5f), d = (aim - m).normalized; d = Vector3.RotateTowards(Fore, d, .9f, 0); Fx.Flame(m, d, 62, 4); if ((breathTick -= dt) <= 0) { breathTick = .2f; if (!Ghost) foreach (var x in Nearby(m, 70)) if (x.Struck(m, m + d * 66, 6, out var p)) x.Hit(new Strike { Damage = 55 * Might, Poise = 9, At = p, From = m, By = this }); } }
            if (Wrecked || !Manned) want = 0; Speed = Mathf.MoveTowards(Speed, want * (slow > 0 ? .5f : 1), Spec.Speed * (want > Speed ? .9f : 1.7f) * dt); want = 0; vel = Fore * Speed;
            if (dashTime > 0) { dashTime -= dt; vel += dash * Mathf.Clamp01(dashTime * 3); if (volley == 0 && !Ghost && Area(transform.position + Fore * Radius, 0, 360, Radius * .8f, !Foe, new Strike { Damage = Spec.RamPoise * 5 * Might, Poise = Spec.RamPoise * 1.6f, From = transform.position, By = this, Heavy = true }) > 0) { dashTime = 0; Speed *= .3f; CameraRig.Shake(.8f, transform.position); Fx.Sparks(transform.position + Fore * Radius + Vector3.up * Spec.Clearance, 3); Sound.Play("hit_flesh", transform.position); } }
            if (!Ghost && vel.sqrMagnitude > 30 && trample <= 0 && !aloft) { trample = .35f; foreach (var x in Nearby(transform.position, 0)) if (x.Tall < 5) x.Hit(new Strike { Damage = 45 * Might, Poise = 60, At = x.Centre, From = transform.position, By = this, Heavy = true }); }
            Vector3 pos = transform.position + new Vector3(vel.x, 0, vel.z) * dt;
            foreach (var a in All) if (a is Giant g && g.Alive) { float d = Flat(pos, g.transform.position), min = g.Radius + Radius * .7f; if (d < min && d > .01f) { Vector3 away = (pos - g.transform.position) / d; away.y = 0; pos += away * (min - d); } }
            pos = Spec.Clearance > 12 ? Land.Clamp(pos) : March.Slide(pos, Radius * .6f, true);
            if (aloft) { rise -= 24 * dt; lift += rise * dt; if (lift <= 0 && rise < 0) { lift = 0; aloft = false; Fx.Dust(pos, 2.5f); CameraRig.Shake(.5f, pos); Sound.Play("trample", pos, .8f); if (slam) { slam = false; transform.position = pos; Pulse(16, 170, 60); } } }
            transform.position = new Vector3(pos.x, gait.Ground + lift, pos.z); Pose(dt);
        }
        float slow, volleyWait;
        void Pose(float dt)
        {
            sink = Mathf.MoveTowards(sink, Wrecked ? .32f : 1, dt * (Wrecked ? 1.1f : .5f)); if (dt > 0) lean = Mathf.Lerp(lean, 0, 1 - Mathf.Exp(-2 * dt)); float t = Time.time, bob = Mathf.Sin(t * 1.3f) * .05f * Spec.Clearance * .2f;
            var yaw = Quaternion.Euler(0, Yaw, 0); var tilt = Quaternion.Slerp(Quaternion.identity, Quaternion.FromToRotation(Vector3.up, gait.Tilt == Vector3.zero ? Vector3.up : gait.Tilt), .45f);
            var rot = tilt * yaw * Quaternion.Euler(Mathf.Clamp(Speed * .12f, -3, 4) + (dashTime > 0 ? 7 : 0) + (Wrecked ? 9 : 0), 0, -lean * .10f + (Wrecked ? 7 : 0));
            Vector3 hip = transform.position + Vector3.up * (Spec.Clearance * sink + bob); body.position = hip; body.rotation = rot; roll += Speed * dt; wind += (Wrecked ? 6 : 38 + Speed * 5) * dt; for (int i = 0; i < wheels.Length; i++) { var q = Spec.Wheels[i]; wheels[i].localRotation = q.Turn(q.Sail ? wind * q.Rate : roll / q.R * Mathf.Rad2Deg * q.Rate * .4f * (q.At.z < 0 ? -1 : 1)); } if (dt > 0) gait.Tick(hip, rot, Yaw, vel, dt, aloft ? 1 : 0);
        }
        /// <summary>Follows a networked position.</summary>
        public void Follow(Vector3 to, float yaw, float dt)
        {
            Vector3 p = transform.position, d = to - p; d.y = 0; if (d.sqrMagnitude > 3600) { p = to; d = Vector3.zero; } float k = 1 - Mathf.Exp(-8 * dt); vel = d * (k / Mathf.Max(dt, .001f)); Speed = vel.magnitude; p += d * k; Yaw = Mathf.LerpAngle(Yaw, yaw, k);
            transform.position = new Vector3(p.x, gait.Ground, p.z); Pose(dt); Glint(dt);
        }
        public void Place(Vector3 at, float yaw) { Yaw = yaw; Speed = lift = rise = dashTime = 0; aloft = slam = false; vel = Vector3.zero; transform.position = Land.On(at); gait.Snap(transform.position + Vector3.up * Spec.Clearance, yaw); gait.Tick(transform.position + Vector3.up * Spec.Clearance, Quaternion.Euler(0, yaw, 0), yaw, Vector3.zero, .001f, 0); Pose(0); }
        public void Restore(float share = 1) { Hp = Mathf.Max(Hp, Max * share); Rune = 100; }

        public override void Hit(Strike s)
        {
            if (!Open) return; float d = s.Damage; bool warded = Ward > .5f && Rune > 0;
            if (warded) { Rune -= d * .22f; d *= .25f; Fx.Rune(s.At, 1.5f); Sound.Play("block", s.At, .8f); if (Rune <= 0) { Rune = 0; Guarding = false; } } else { Fx.Sparks(s.At, 1.6f); Sound.Play("hit_wood", s.At); }
            if (s.Slow) slow = 3; Hp = Mathf.Max(0, Hp - d); Mending = 0; Flinch(.7f); if (Mine) Game.Hurt(d / Max); if (Hp <= 0) { dashTime = 0; aloft = false; lift = 0; volley = 0; breath = 0; Fx.Dust(transform.position, 4); Fx.Sparks(body.position, 4); Sound.Play("ram", transform.position, 1, .6f); if (Mine) Game.WalkerLost(); }
        }
        public override float Near(Vector3 p) => Flat(p, transform.position) - Radius;
        public override bool Struck(Vector3 a, Vector3 b, float r, out Vector3 at)
        {
            Vector3 c = body.position; float w = Radius; if (Touch(a, b, c + Vector3.up * w * .3f, w + r, out at) || Touch(a, b, c + Vector3.up * (w + Spec.Height * .12f), w * .7f + r, out at)) return true;
            for (int i = 0; i < gait.Count; i++) { Vector3 f = gait.Foot(i); if (Touch(a, b, f + Vector3.up * .8f, .7f + r, out at) || Touch(a, b, Vector3.Lerp(f, c, .5f), .7f + r, out at)) return true; } return false;
        }
        public override int Tread(Vector4[] into, int k) => gait.Tread(into, k, Mathf.Clamp(Spec.Legs[0].Thick * 3, 1.2f, 4));
    }
}
