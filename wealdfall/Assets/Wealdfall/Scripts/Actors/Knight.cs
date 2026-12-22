using UnityEngine;

namespace Wealdfall
{
    /// <summary>The player on foot: stamina, sword, shield, roll and flask. Climbs into a walker to pilot it.</summary>
    public sealed class Knight : Actor
    {
        public Actor Lock; public float Stamina = 100, MaxStamina = 100, Might = 1; public int Draughts = 4, MaxDraughts = 4, Hue; public Walker Ride; public Act Doing; public float Since; public byte Seq;
        Humanoid rig; Vector3 vel, rollDir; bool struck, again; float drain, guardFor, regen, fall; Giant heart;
        public override bool Open => Alive && Ride == null; public float Pace => vel.magnitude;
        public bool Busy => Humanoid.Span(Doing) > 0 && Since < Humanoid.Span(Doing);

        public static Knight Make(int hue, Vector3 at)
        {
            var k = new GameObject("Knight").AddComponent<Knight>(); k.Hue = hue; k.Radius = .45f; k.Tall = 1.9f; k.rig = new Humanoid(k.transform, 0, hue); k.Skin(); k.transform.position = Land.On(at); return k;
        }
        public void Begin(Act a) { Doing = a; Since = 0; struck = again = false; Seq++; }

        public void Tick(float dt)
        {
            Glint(dt); Since += dt; if (Busy == false && Doing != Act.None && Doing != Act.Block && Doing != Act.Fallen && Doing != Act.Pilot) { if (Doing == Act.Light && again) { Begin(Act.Light2); Swing(); } else Doing = Act.None; }
            if (Lock != null && (!Lock.Open || Flat(Lock.transform.position, transform.position) > (Lock is Giant ? 190 : 45))) Lock = null; if (Pad.Down(Verb.Lock)) Lock = Lock != null ? null : Seek();
            if (Ride != null) { Pilot(dt); return; }
            if (!Alive) { rig.Pose(Act.Fallen, Since, 0, dt); Ground(dt); return; }
            regen -= dt; if (regen <= 0) Stamina = Mathf.Min(MaxStamina, Stamina + (Doing == Act.Block ? 14 : 38) * dt);
            Vector3 wish = CameraRig.Flat(Pad.Move); bool free = !Busy; float speed = 0;
            if (Pad.Down(Verb.Strike)) { if (free || Doing == Act.Block) { if (Spend(16)) { Begin(Act.Light); Swing(); } } else if (Doing == Act.Light && Since > .2f && Stamina > 8 && !again) { again = true; Stamina -= 16; } }
            else if (Pad.Down(Verb.Heavy) && free && Spend(30)) { Begin(Act.Heavy); Swing(); }
            else if (Pad.Down(Verb.Dodge) && (free || Doing == Act.Block || Doing == Act.Light && Since > .36f) && Spend(20)) { rollDir = wish.sqrMagnitude > .04f ? wish.normalized : -Fore; if (wish.sqrMagnitude > .04f) Yaw = Heading(Vector3.zero, rollDir); Begin(Act.Roll); Sound.Play("roll", transform.position); }
            else if (Pad.Down(Verb.Mend) && free && Draughts > 0 && Hp < Max) { Begin(Act.Drink); Sound.Play("draught", transform.position); }
            free = !Busy; bool guard = Pad.Held(Verb.Guard) && free; if (guard && Doing != Act.Block) { Doing = Act.Block; guardFor = 0; } else if (!guard && Doing == Act.Block) Doing = Act.None; guardFor += dt;
            switch (Doing)
            {
                case Act.None: case Act.Block: { bool run = Pad.Held(Verb.Sprint) && wish.sqrMagnitude > .2f && Stamina > 1 && Doing == Act.None; speed = Doing == Act.Block ? 2.4f : run ? 8.4f : 5.4f; if (run) { Stamina -= 11 * dt; regen = .4f; } vel = Vector3.Lerp(vel, wish * speed, 1 - Mathf.Exp(-11 * dt)); if (Lock != null && !run) Turn(Heading(transform.position, Lock.transform.position), dt); else if (wish.sqrMagnitude > .03f) Turn(Heading(Vector3.zero, wish), dt); break; }
                case Act.Roll: vel = rollDir * (10.5f * (1 - Since * .9f)); break;
                case Act.Drink: vel = Vector3.Lerp(vel, wish * 1.8f, 1 - Mathf.Exp(-8 * dt)); if (!struck && Since > .7f) { struck = true; Draughts--; Hp = Mathf.Min(Max, Hp + Max * .48f); Fx.Rune(Centre, 1.4f); } break;
                case Act.Plunge: vel = Vector3.zero; if (!struck && Since > .92f) { struck = true; if (heart != null) heart.Pierce(this); } break;
                default: vel = Vector3.Lerp(vel, Vector3.zero, 1 - Mathf.Exp(-6 * dt)); if (Doing != Act.Hurt && Doing != Act.Parry) Cut(dt); break;
            }
            transform.position += vel * dt; Ground(dt); rig.Pose(Doing, Since, vel.magnitude, dt); if (vel.magnitude > 3 && (drain -= vel.magnitude * dt) < 0) { drain = 2.3f; Sound.Play("step_knight", transform.position, .35f); }
        }
        void Turn(float to, float dt) => Yaw = Mathf.MoveTowardsAngle(Yaw, to, 620 * dt);
        bool Spend(float n) { if (Stamina <= 1) return false; Stamina = Mathf.Max(0, Stamina - n); regen = .65f; return true; }
        void Swing() { var t = Lock ?? CameraRig.AimedAt; if (t != null && t.Near(transform.position) < 7) Yaw = Heading(transform.position, t.transform.position); else if (Pad.Move.sqrMagnitude > .04f) Yaw = Heading(Vector3.zero, CameraRig.Flat(Pad.Move)); Sound.Play(Doing == Act.Heavy ? "heavy" : "swing", transform.position, .7f); }
        void Cut(float dt)
        {
            bool heavy = Doing == Act.Heavy; float at = heavy ? .56f : .24f; if (Since > at - .1f && Since < at + .06f) vel += Fore * ((heavy ? 26 : 20) * dt); if (struck || Since < at) return; struck = true;
            var s = new Strike { Damage = (heavy ? 58 : 26) * Might, Poise = heavy ? 34 : 11, From = transform.position, By = this, Heavy = heavy }; bool any = false;
            for (int i = All.Count - 1; i >= 0; i--) { if (i >= All.Count) continue; var a = All[i]; if (!a.Foe || !a.Open || a.Near(transform.position) > (heavy ? 3.1f : 2.7f)) continue; if (!(a is Giant) && Mathf.Abs(Mathf.DeltaAngle(Yaw, Heading(transform.position, a.transform.position))) > 70) continue; s.At = Centre + Fore * 1.4f; a.Hit(s); any = true; }
            if (any) { Sound.Play("hit_flesh", transform.position); CameraRig.Shake(heavy ? .5f : .28f, transform.position); }
        }
        void Ground(float dt)
        {
            Vector3 p = March.Slide(transform.position, Radius, false); float g = Land.Height(p.x, p.z), y = Mathf.Max(p.y, g); if (p.y > g + .05f) { fall += 22 * dt; y = Mathf.Max(g, p.y - fall * dt); } else fall = 0;
            p.y = Mathf.Max(y, Land.Water - 1.1f); transform.position = p; transform.rotation = Quaternion.Euler(0, Yaw, 0);
        }
        Actor Seek()
        {
            Actor best = null; float score = float.MaxValue; Vector3 from = CameraRig.I.transform.position, f = CameraRig.I.transform.forward; float reach = Ride != null ? 180 : 38;
            foreach (var a in All) { if (!a.Foe || !a.Open) continue; Vector3 d = a.Centre - from; float far = d.magnitude; if (far > (a is Giant ? 180 : reach)) continue; float s = Vector3.Angle(f, d) + far * .22f; if (Vector3.Angle(f, d) < 58 && s < score) { score = s; best = a; } } return best;
        }

        // ---------------------------------------------------------------- piloting
        void Pilot(float dt)
        {
            var w = Ride; transform.position = w.Helm; Yaw = Mathf.LerpAngle(Yaw, CameraRig.Yaw, 1 - Mathf.Exp(-9 * dt)); transform.rotation = Quaternion.Euler(0, Yaw, 0); vel = Vector3.zero; Doing = Act.Pilot; rig.Pose(Act.Pilot, 0, 0, dt); Stamina = Mathf.Min(MaxStamina, Stamina + 38 * dt);
            Vector3 aim = Lock != null ? Lock is Giant g ? g.Weak : Lock.Centre : CameraRig.Aim; Actor seek = Lock ?? CameraRig.AimedAt;
            w.Guarding = Pad.Held(Verb.Guard); w.Drive(CameraRig.Flat(Pad.Move), Pad.Held(Verb.Sprint), dt); w.Aim(aim, seek, Pad.Held(Verb.Strike) && !w.Guarding && w.Mending <= 0, dt);
            if (Pad.Down(Verb.Dodge)) w.Leap(); if (Pad.Down(Verb.Heavy)) w.Ram(); if (Pad.Down(Verb.Skill)) w.Skill(aim, seek); if (Pad.Down(Verb.Mend)) Game.MendWalker();
        }
        public void Mount(Walker w) { Ride = w; w.Driver = this; w.Manned = true; Doing = Act.Pilot; Seq++; CameraRig.Face(w.Yaw); Sound.Play("mend", w.transform.position, .5f, .8f); }
        public void Dismount(bool thrown = false)
        {
            if (Ride == null) return; var w = Ride; Ride = null; w.Driver = null; w.Manned = false; w.Guarding = false; Vector3 p = w.transform.position + Quaternion.Euler(0, w.Yaw, 0) * Vector3.right * (w.Radius + 1.6f); transform.position = Land.On(March.Slide(p, Radius, false)); Yaw = w.Yaw; fall = 0; Begin(thrown ? Act.Roll : Act.None); rollDir = Fore; if (Lock != null && !(Lock is Giant)) Lock = null;
        }
        /// <summary>Starts the killing stroke on a toppled giant.</summary>
        public void Execute(Giant g) { if (Busy) return; heart = g; Yaw = Heading(transform.position, g.Weak); Begin(Act.Plunge); }

        public override void Hit(Strike s)
        {
            if (!Open || Game.Safe) return; if (Doing == Act.Roll && Since > .04f && Since < .42f || Doing == Act.Plunge) return; float d = s.Damage;
            if (Doing == Act.Block && Mathf.Abs(Mathf.DeltaAngle(Yaw, Heading(transform.position, s.From))) < 85)
            {
                if (guardFor < .2f && !s.Bolt && s.By is Prowler p) { p.Parried(); Begin(Act.Parry); Fx.Sparks(Centre + Fore * .6f, 1.6f); Sound.Play("parry", transform.position); return; }
                float cost = d * .7f; if (Stamina > cost * .5f) { Stamina = Mathf.Max(0, Stamina - cost); regen = .8f; d *= .15f; Fx.Sparks(Centre + Fore * .5f); Sound.Play("block", transform.position); if (Stamina <= 0) Begin(Act.Hurt); Wound(d); return; }
            }
            Fx.Blood(Centre); Sound.Play("hit_flesh", transform.position); if (d > Max * .1f && Doing != Act.Heavy) { Begin(Act.Hurt); vel = (transform.position - s.From).normalized * 4; vel.y = 0; } Wound(d);
        }
        void Wound(float d) { Hp = Mathf.Max(0, Hp - d); Flinch(); Game.Hurt(d / Max); if (Hp <= 0) { Begin(Act.Fallen); Lock = null; Game.Fell(); } }
        public void Rise(Vector3 at, float yaw) { Ride = null; Hp = Max; Stamina = MaxStamina; Draughts = MaxDraughts; Yaw = yaw; vel = Vector3.zero; fall = 0; transform.position = Land.On(at); Doing = Act.None; Since = 0; Lock = null; }
    }
}
