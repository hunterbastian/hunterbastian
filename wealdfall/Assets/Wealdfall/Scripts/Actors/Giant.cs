using System.Collections.Generic;
using UnityEngine;

namespace Wealdfall
{
    public enum Move : byte { None, Bite, Charge, Tail, Stomp, Special, Topple, Slain, Sleep, Wake }

    /// <summary>
    /// One of the three old beasts. Whoever leads the march thinks for it and shares its pose; every player
    /// works out for themselves whether a blow lands on them, so dodging is always judged on your own screen.
    /// </summary>
    public sealed class Giant : Actor
    {
        struct Fall { public Vector3 At; public float When, Radius; public bool Warned; }
        public static readonly Giant[] Known = new Giant[3];
        public int Index; public BeastSpec Spec; public Move Doing = Move.Sleep; public float Since, Poise, MaxPoise; public byte Seq; public int Phase = 1, Life; public Vector3 Aim, Home; public bool Awake => Doing != Move.Sleep && Doing != Move.Slain;
        BeastRig rig; Vector3 vel, goal; float goalYaw, owed, rest = 2, dealt, dealtWait, slow, reach, k, stalk = 1; bool hitDone, warned; int lastMove; readonly List<Fall> rain = new List<Fall>(); Actor prey; bool Lead => Game.Leads;
        static readonly float[] spans = { 0, 2f, 3.5f, 2f, 2.3f, 4.6f, 7.5f, 9, 0, 3.4f };
        public override bool Open => Alive && Doing != Move.Slain; public override Vector3 Centre => rig.Chest; public float ArenaRadius => Land.Arenas[Index].Radius; public Vector3 HeadAt => rig.HeadAt;
        /// <summary>Where bolts and swords hurt most.</summary>
        public Vector3 Weak => rig.HeadAt; public bool Helpless => Doing == Move.Topple && Since > .8f && Since < spans[(int)Move.Topple] - .6f;

        public static Giant Make(int index)
        {
            var b = Beasts.Giants[index]; var g = new GameObject(b.Name).AddComponent<Giant>(); g.Index = index; g.Spec = b; g.k = b.Scale; g.Title = b.Title; g.Foe = true; g.Level = b.Level; g.Radius = b.Radius; g.Tall = b.Hip * g.k * 1.5f; g.Max = g.Hp = Relay.GiantMax[index]; g.MaxPoise = 130 + b.Level * 16;
            g.reach = Mathf.Min((b.NeckRoot.z + b.NeckLen + b.Head) * g.k, 44); g.rig = new BeastRig(b, g.transform, b.Name.ToLowerInvariant()); var a = Land.Arenas[index]; g.Home = Land.On(a.X, a.Z); g.Yaw = 200 + index * 70; g.goal = g.Home; g.goalYaw = g.Yaw; g.transform.position = g.Home; g.Skin();
            g.rig.Gait.OnStep = p => { float big = Mathf.Sqrt(g.k * b.Hip / 14); Sound.Play("step_giant", p, .8f * big, 1.1f / big); CameraRig.Shake(.42f * big, p); Fx.Dust(p, 1.5f * big); }; g.rig.Snap(g.Home, g.Yaw); Known[index] = g; for (int i = 0; i < 40; i++) g.rig.Tick(g.Home, g.Yaw, Vector3.zero, g.Home + g.Fore * 20, 0, 0, 0, 1, 0, 0, .1f); return g;
        }

        // ---------------------------------------------------------------- each frame
        public void Tick(float dt)
        {
            Glint(dt); Since += dt; slow = Mathf.Max(0, slow - dt); if (dealt > 0 && (dealtWait -= dt) <= 0) { Game.HitGiant(Index, Mathf.Min(600, dealt), Life); dealt = Mathf.Max(0, dealt - 600); dealtWait = .1f; }
            if (Doing == Move.Slain) { vel = Vector3.zero; if (Since < 14) rig.Tick(transform.position - Vector3.up * Mathf.Max(0, Since - 9) * 1.6f * k, Yaw, vel, HeadAt + Fore, 0, .5f, 0, 1, 0, 16, dt); else Show(false); return; }
            if (Lead) Think(dt); else { Vector3 p = transform.position, d = goal - p; d.y = 0; if (d.sqrMagnitude > 2500) { p = goal; d = Vector3.zero; } float e = 1 - Mathf.Exp(-6 * dt); vel = d * (e / Mathf.Max(dt, .001f)); vel = Vector3.ClampMagnitude(vel, 60); transform.position = Land.On(p + d * e); Yaw = Mathf.LerpAngle(Yaw, goalYaw, e); }
            Blows(dt); Rain(); Posture(dt); if (Poise > 0 && Doing != Move.Topple) Poise = Mathf.Max(0, Poise - 3.2f * dt);
        }
        void Show(bool on) { foreach (var r in skin) if (r != null && r.enabled != on) r.enabled = on; }
        public void Begin(Move m, Vector3 aim) { Doing = m; Since = 0; hitDone = warned = false; Aim = aim; Seq++; Announce(m); }
        void Announce(Move m)
        {
            string roar = "roar_" + Spec.Name.ToLowerInvariant();
            if (m == Move.Wake) { Sound.Play(roar, HeadAt); CameraRig.Shake(1, HeadAt); Game.GiantWoke(this); } else if (m == Move.Special) Sound.Play(roar, HeadAt, .9f, 1.12f); else if (m == Move.Charge) Sound.Play(roar, HeadAt, .7f, 1.3f);
            else if (m == Move.Topple) { Sound.Play("topple", transform.position); CameraRig.Shake(1, transform.position); Fx.Dust(transform.position, 6); rain.Clear(); Game.GiantToppled(this); } else if (m == Move.Slain) { Sound.Play("slain", transform.position); Sound.Play(roar, HeadAt, .8f, .7f); rain.Clear(); }
        }

        // ---------------------------------------------------------------- the lead's half: choosing
        void Think(float dt)
        {
            float home = Flat(transform.position, Home); prey = Doing == Move.Sleep ? Scan(ArenaRadius + 6) : Scan(ArenaRadius + 95); if (Doing == Move.Sleep) { vel = Vector3.zero; if (prey != null) Begin(Move.Wake, prey.transform.position); return; }
            float span = spans[(int)Doing] * (Phase == 2 && Doing != Move.Topple ? .86f : 1); if (Doing != Move.None && Since >= span) { if (Doing == Move.Topple) Poise = 0; Doing = Move.None; Since = 0; rest = (Phase == 2 ? .4f : .9f) + Random.value * .8f; Seq++; }
            float top = Spec.Speed * (Phase == 2 ? 1.18f : 1) * (slow > 0 ? .55f : 1), turn = 62 / Mathf.Sqrt(k) * (slow > 0 ? .6f : 1), want = 0; float lookAt = Yaw;
            if (prey == null || home > ArenaRadius + 110) { lookAt = Heading(transform.position, Home); want = home > 6 ? top : 0; if (home <= 8 && prey == null && Doing == Move.None && Since > 2.5f) { Phase = 1; Poise = 0; Begin(Move.Sleep, Home); Game.GiantSlept(this); return; } }
            else if (Doing == Move.None)
            {
                Vector3 p = prey.transform.position; float far = Flat(transform.position, p) - prey.Radius, off = Mathf.DeltaAngle(Yaw, Heading(transform.position, p)); lookAt = Heading(transform.position, p); want = far > reach * .75f ? top : far < reach * .3f ? -top * .4f : 0; if (Mathf.Abs(off) > 70) want *= .3f; rest -= dt;
                if (rest <= 0) Begin(Choose(far, off), p + Ahead(prey));
            }
            else if (Doing == Move.Bite && Since < .8f || Doing == Move.Charge && Since < .95f || Doing == Move.Special && Since < 1f) { Vector3 p = prey.transform.position; lookAt = Heading(transform.position, p); turn *= 1.3f; if (!warned) Aim = p + Ahead(prey) * (Doing == Move.Special ? 2.6f : 1); }
            Yaw = Mathf.MoveTowardsAngle(Yaw, lookAt, turn * dt); stalk = Mathf.MoveTowards(stalk, want, top * 1.6f * dt); vel = Doing == Move.Charge && Since > 1.2f && Since < 2.6f ? Fore * (Spec.Speed * 2.7f + 10) : Doing == Move.None || prey == null ? Fore * stalk : Fore * stalk * .2f;
            Vector3 q = Land.Clamp(transform.position + vel * dt); transform.position = Land.On(q); if (Phase == 1 && Hp < Max * .5f && Doing == Move.None) { Phase = 2; Begin(Move.Special, prey != null ? prey.transform.position : q + Fore * 30); }
        }
        static Vector3 Ahead(Actor a) => a is Walker w ? w.Fore * (w.Speed * .5f) : Vector3.zero;
        Actor Scan(float within)
        {
            Actor best = null; float score = float.MaxValue; foreach (var a in All) { if (a.Foe || !(a.Open || a is Walker g && g.Ghost && g.Alive) || a is Walker w && !w.Manned) continue; float h = Flat(a.transform.position, Home), d = Flat(a.transform.position, transform.position); if (h > within) continue; if (a == prey) d *= .7f; if (d < score) { score = d; best = a; } } return best;
        }
        Move Choose(float far, float off)
        {
            Move m; if (Mathf.Abs(off) > 105 && far < TailReach) m = Move.Tail; else if (far > reach * 1.35f) m = Random.value < (far < 58 ? .55f : .25f) ? Move.Charge : Move.Special; else { float r = Random.value; m = r < .42f ? Move.Bite : r < .64f ? Move.Stomp : r < .78f ? Move.Tail : r < .9f ? Move.Special : Move.Charge; if (m == Move.Tail && Mathf.Abs(off) < 60) m = Move.Bite; }
            if ((int)m == lastMove && Random.value < .6f) m = far < reach ? Move.Stomp : Move.Charge; lastMove = (int)m; return m;
        }
        float TailReach => Mathf.Min((-Spec.TailRoot.z + Spec.TailLen) * k, 52); float StompReach => 12 + 9 * k * Mathf.Sqrt(Spec.Girth / 4);

        // ---------------------------------------------------------------- everyone's half: warning and landing blows
        void Blows(float dt)
        {
            Vector3 p = transform.position; float dmg = Spec.Damage * (Phase == 2 ? 1.15f : 1);
            if (!warned) switch (Doing)
            {
                case Move.Bite: if (Since > .3f) { warned = true; Fx.Warn(p, Yaw, 64, reach + 3, .85f); } break;
                case Move.Charge: if (Since > .95f) { warned = true; Fx.Lane(p, Yaw, Radius * 2.1f, (Spec.Speed * 2.7f + 10) * 1.4f + Radius, .9f); } break;
                case Move.Tail: warned = true; Fx.Warn(p, Yaw + 180, 190, TailReach, 1.05f); break;
                case Move.Stomp: warned = true; Fx.Warn(p, 0, 360, StompReach, 1.2f); break;
                case Move.Special: if (Since > 1f) { warned = true; Special(p); } break;
            }
            if (hitDone) return;
            if (Doing == Move.Bite && Since > 1.15f) { hitDone = true; Fell(p, Yaw, 64, reach + 3, dmg); Sound.Play("stomp", HeadAt, .7f, 1.4f); CameraRig.Shake(.6f, HeadAt); Fx.Dust(Land.On(HeadAt), 2); }
            else if (Doing == Move.Tail && Since > 1.05f) { hitDone = true; Fell(p, Yaw + 180, 190, TailReach, dmg * .8f); Sound.Play("trample", p); Fx.Dust(p - Fore * TailReach * .7f, 3); }
            else if (Doing == Move.Stomp && Since > 1.2f) { hitDone = true; Fell(p, 0, 360, StompReach, dmg * .95f); Fx.Ring(p, StompReach * 1.15f, .5f, new Color(.8f, .6f, .4f)); Sound.Play("stomp", p); CameraRig.Shake(1, p); Fx.Dust(p + Fore * 4 * k, 5); }
            else if (Doing == Move.Charge && Since > 1.2f && Since < 2.7f) { foreach (var a in All) if (!a.Foe && a.Open && a.Near(p + Fore * Radius * .6f) < Radius && !gored.Contains(a)) { gored.Add(a); a.Hit(new Strike { Damage = dmg * 1.2f, At = a.Centre, From = p, By = this, Heavy = true }); break; } }
            else if (Doing != Move.Charge) gored.Clear();
        }
        readonly HashSet<Actor> gored = new HashSet<Actor>();
        void Fell(Vector3 p, float yaw, float arc, float r, float dmg) => Area(p, yaw, arc, r, false, new Strike { Damage = dmg, Poise = 30, From = p, By = this, Heavy = true });

        /// <summary>Vharn breathes a cone of ember. Ossuar's cry shakes boulders out of the hills. Eldrith looses her quills.</summary>
        void Special(Vector3 p)
        {
            if (Index == 0) { Fx.Warn(p, Yaw, 62, 66, 1.1f); return; } var r = new System.Random(Seq * 7919 + Index * 31 + Phase); int n = (Index == 1 ? 10 : 17) + (Phase == 2 ? 6 : 0);
            for (int i = 0; i < n; i++) { float a = (float)r.NextDouble() * 6.283f, d = Mathf.Sqrt((float)r.NextDouble()) * (Index == 1 ? 34 : 24) * (i < 3 ? .25f : 1); rain.Add(new Fall { At = Land.On(Aim.x + Mathf.Cos(a) * d, Aim.z + Mathf.Sin(a) * d), When = Since + 1.3f + i * .13f, Radius = Index == 1 ? 7.5f : 4 }); }
        }
        float breathe;
        void Rain()
        {
            if (Doing != Move.Special) return; if (Index == 0 && Since > 2.1f && Since < 3.9f) { Vector3 m = HeadAt, d = Quaternion.Euler(0, Yaw, 0) * new Vector3(0, -.32f, 1).normalized; Fx.Flame(m, d, 62, 3.5f); if ((breathe -= Time.deltaTime) <= 0) { breathe = .3f; Area(transform.position, Yaw, 62, 66, false, new Strike { Damage = Spec.Damage * .30f, From = transform.position, By = this, Bolt = true }); } }
            for (int i = rain.Count - 1; i >= 0; i--)
            {
                var f = rain[i]; if (!f.Warned && Since > f.When - 1.2f) { f.Warned = true; rain[i] = f; Fx.Warn(f.At, 0, 360, f.Radius, 1.2f); if (Index == 1) Fx.Shot(WeaponKind.Mangonel, f.At + Vector3.up * 60, f.At, 0, 0, this, null, true, 3); else Fx.Shot(WeaponKind.Ballista, HeadAt + Vector3.up * 6 - Fore * 8, f.At, 0, 0, this, null, true, 1.6f); }
                if (Since < f.When) continue; rain.RemoveAt(i); Area(f.At, 0, 360, f.Radius, false, new Strike { Damage = Spec.Damage * (Index == 1 ? .75f : .42f), From = f.At, By = this, Bolt = true, Heavy = Index == 1 }); Fx.Dust(f.At, Index == 1 ? 3 : 1.3f); Sound.Play(Index == 1 ? "stomp" : "hit_wood", f.At, .5f, Index == 1 ? 1.2f : .8f); CameraRig.Shake(.3f, f.At);
            }
        }

        void Posture(float dt)
        {
            Vector3 look = Doing == Move.None || Doing == Move.Wake ? prey != null ? prey.Centre : HeadAt + Fore * 20 : Aim + Vector3.up * 2; if (!Lead && Doing == Move.None) look = Aim + Vector3.up * 3; float r = 0, gape = .12f, lash = 0, down = 0, rear = 0, side = 0, t = Since;
            switch (Doing)
            {
                case Move.Sleep: down = 1; gape = 0; look = transform.position + Fore * 30; break;
                case Move.Wake: down = Mathf.Clamp01(1 - t * .9f); r = -1; gape = t > 1.2f ? 1 : .1f; rear = t > 1.2f ? 12 : 0; break;
                case Move.Bite: r = t < 1 ? -1 : t < 1.45f ? 1 : 0; gape = t < 1.12f ? 1 : 0; rear = t < 1 ? 7 : -6; break;
                case Move.Charge: r = t < 1.1f ? -1 : .45f; gape = t < 1.1f ? .9f : .3f; rear = t < 1.1f ? 8 : -7; break;
                case Move.Tail: lash = t < .9f ? -1.3f : t < 1.4f ? 1.6f : 0; r = .1f; side = t < .9f ? -5 : 6; break;
                case Move.Stomp: rear = t < 1.12f ? Spec.Shape == BeastShape.Sauropod ? 20 : 15 : -7; r = t < 1.1f ? -1 : .2f; gape = .6f; break;
                case Move.Special: rear = t < 1.6f ? 9 : 0; r = t < 1.7f ? -1 : Index == 0 ? .5f : -.4f; gape = 1; if (Index == 0 && t > 1.9f) look = transform.position + Fore * 50; break;
                case Move.Topple: { float f = Mathf.Clamp01(t * 1.6f) * Mathf.Clamp01((spans[(int)Move.Topple] - t) * 1.2f); down = f; side = 11 * f; gape = .5f + Mathf.Sin(t * 5) * .15f; break; }
            }
            rig.Tick(transform.position, Yaw, vel, look, r, gape, lash, down, rear, side, dt);
        }

        // ---------------------------------------------------------------- being hurt
        public override void Hit(Strike s)
        {
            if (!Open) return; if (Doing == Move.Sleep && Lead) Begin(Move.Wake, s.From); bool head = (s.At - HeadAt).magnitude < Spec.Head * k * .85f; float d = s.Damage * (head ? 1.5f : 1) * (Doing == Move.Topple ? 1.35f : 1); Flinch(.35f); if (s.Slow) slow = 3.5f;
            Fx.Blood(s.At, s.Heavy ? 3 : head ? 2.4f : 1.4f); Sound.Play("hit_flesh", s.At, .7f, .8f); Game.Tally(d, s.At, head); dealt += d; owed -= d; Stagger(s.Poise * (head ? 1.4f : 1));
        }
        public void Stagger(float p) { if (Doing == Move.Topple || Doing == Move.Slain || Doing == Move.Sleep || Doing == Move.Wake) return; Poise += p; if (Poise >= MaxPoise && Lead) { Poise = MaxPoise; Begin(Move.Topple, HeadAt); } }
        /// <summary>The heart strike, delivered on foot while it is down.</summary>
        public void Pierce(Knight by) { if (!Alive) return; float d = Max * .10f; dealt += d; owed -= d; Game.Tally(d, HeadAt, true); Fx.Blood(HeadAt, 6); Fx.Rune(HeadAt, 5); Sound.Play("heavy", HeadAt); Sound.Play("hit_flesh", HeadAt); CameraRig.Shake(1, HeadAt); }

        /// <summary>Health as the march agrees on it, 0 to 1.</summary>
        public void SetHealth(float share, int life, bool slain)
        {
            if (life != Life) { Life = life; Phase = 1; Poise = dealt = owed = 0; Doing = Move.Sleep; Since = 0; transform.position = goal = Home; Show(true); rig.Snap(Home, Yaw); } float before = Hp; Hp = slain ? 0 : Mathf.Max(1, share * Max); if (Lead && Game.Online && Hp < before) { owed += (before - Hp) * (1 + .6f * (Game.Party - 1)); if (owed > 0) { Stagger(owed * .2f); owed = 0; } }
            if (slain && Doing != Move.Slain) { bool seen = before > 0 && Awake; Begin(Move.Slain, HeadAt); if (seen) Game.GiantFell(this); else { Since = 20; Show(false); } }
        }
        public GiantPose Share() => new GiantPose { Giant = Index, X = transform.position.x, Z = transform.position.z, Yaw = Yaw, Phase = (byte)Phase, Move = (byte)Doing, Seq = Seq, TX = Aim.x, TZ = Aim.z };
        public void Obey(in GiantPose p)
        {
            goal = Land.On(p.X, p.Z); goalYaw = p.Yaw; Phase = p.Phase; Vector3 aim = Land.On(p.TX, p.TZ); if (Doing == Move.Slain) { Seq = p.Seq; return; } if (p.Seq != Seq && (Move)p.Move != Move.Slain) { Begin((Move)p.Move, aim); } Seq = p.Seq; Aim = aim;
        }
        public override float Near(Vector3 p) { float d = Flat(p, transform.position) - Radius; for (int i = 0; i < rig.Gait.Count; i++) d = Mathf.Min(d, Flat(p, rig.Gait.Foot(i)) - Spec.Legs[0].Thick * k); if (Doing == Move.Topple) d = Mathf.Min(d, Flat(p, HeadAt) - Spec.Head * .5f * k); return d; }
        public override bool Struck(Vector3 a, Vector3 b, float r, out Vector3 at)
        {
            if (Touch(a, b, HeadAt, Spec.Head * .42f * k + r, out at)) return true; Vector3 hip = transform.position + Vector3.up * (Spec.Hip * k * (Doing == Move.Topple || Doing == Move.Sleep ? .4f : 1)); float g = Spec.Girth * k;
            for (int i = -1; i <= 1; i++) if (Touch(a, b, hip + Fore * (i * Spec.Length * .36f * k), g * .85f + r, out at)) return true; for (int i = 1; i < 4; i++) if (Touch(a, b, Vector3.Lerp(rig.Chest, HeadAt, i / 4f), g * .42f + r, out at)) return true;
            for (int i = 0; i < rig.Gait.Count; i++) { Vector3 f = rig.Gait.Foot(i); for (int j = 0; j < 3; j++) if (Touch(a, b, Vector3.Lerp(f, hip, .1f + j * .28f), Spec.Legs[0].Thick * k + r, out at)) return true; } at = b; return false;
        }
        public override int Tread(Vector4[] into, int n) => rig.Gait.Tread(into, n, Spec.Legs[0].Thick * k * 2.2f);
    }
}
