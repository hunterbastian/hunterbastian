using System.Collections.Generic;
using UnityEngine;

namespace Wealdfall
{
    /// <summary>A barrow-wight or carrion runner. Camps are each player's own, so no one steals your fight. At most two attack at once.</summary>
    public sealed class Prowler : Actor
    {
        public bool Runner; public int Camp; Humanoid man; BeastRig beast; Vector3 vel, home, aim; float since, wait, stun, circle, dead, poise, roam; int state; Act act; bool hit; Actor prey; static readonly List<Prowler> busy = new List<Prowler>();
        public bool Gone => dead > 6; public override Vector3 Centre => transform.position + Vector3.up * (Runner ? 1.4f : 1.1f);
        public static Prowler Make(bool runner, Vector3 at, int camp, int seed)
        {
            var p = new GameObject(runner ? "Runner" : "Wight").AddComponent<Prowler>(); p.Runner = runner; p.Camp = camp; p.Foe = true; p.home = p.transform.position = Land.On(at); p.Yaw = seed * 77 % 360; p.circle = seed % 2 == 0 ? 1 : -1; float far = Flat(at, Vector3.zero); p.Level = 1 + (int)(far / 110); float grow = 1 + p.Level * .12f;
            if (runner) { p.beast = new BeastRig(Beasts.Raptor, p.transform, "raptor"); p.beast.Snap(p.home, p.Yaw); p.Title = "Carrion Runner"; p.Max = p.Hp = Beasts.Raptor.Hp * grow; p.Radius = .75f; p.Tall = 1.9f; } else { p.man = new Humanoid(p.transform, 1, 0, 1.05f); p.Title = "Barrow-Wight"; p.Max = p.Hp = 95 * grow; p.Radius = .5f; p.Tall = 2; }
            p.Skin(); return p;
        }
        protected override void OnDisable() { base.OnDisable(); busy.Remove(this); }
        void Release() => busy.Remove(this);
        public void Parried() { stun = 2.4f; state = 0; Release(); act = Act.Hurt; since = 0; }

        public void Tick(float dt)
        {
            Glint(dt); since += dt; Vector3 p = transform.position; float speed = 0;
            if (!Alive) { dead += dt; if (dead > 4) transform.position = p - Vector3.up * dt * .8f; Show(0, dt, Mathf.Clamp01(dead * 2)); return; }
            stun -= dt; wait -= dt; poise = Mathf.Max(0, poise - 9 * dt); if (prey == null || !prey.Open || (roam -= dt) < 0) { roam = 1; prey = Seek(); }
            float d = prey != null ? prey.Near(p) : 999; Vector3 at = prey != null ? prey.transform.position : home; bool lost = Flat(p, home) > 75; if (lost) { prey = null; Release(); state = 0; Hp = Mathf.Min(Max, Hp + 20 * dt); }
            Vector3 go = Vector3.zero; float top = Runner ? Beasts.Raptor.Speed * 1.05f : 4.3f, span = Runner ? 1.05f : heavy ? 1.35f : .95f, land = Runner ? .5f : heavy ? .8f : .46f;
            if (stun > 0) { }
            else if (state == 1)
            {
                if (since < land * .75f) Yaw = Mathf.MoveTowardsAngle(Yaw, Heading(p, at), 200 * dt); if (Runner && since > .22f && since < .62f) go = Fore * 2.1f; else if (!Runner && since > land - .16f && since < land + .05f) go = Fore * 1.1f;
                if (!hit && since > land) { hit = true; if (prey != null && prey.Near(p) < (Runner ? 2.1f : 2.5f) && Mathf.Abs(Mathf.DeltaAngle(Yaw, Heading(p, at))) < 65) prey.Hit(new Strike { Damage = (Runner ? 13 : heavy ? 26 : 16) * (1 + Level * .1f), Poise = 5, At = prey.Centre, From = p, By = this }); else Sound.Play("swing", p, .4f); }
                if (since > span) { state = 0; act = Act.None; wait = Random.Range(.9f, 2.2f); Release(); }
            }
            else if (prey == null) { Vector3 h = home - p; h.y = 0; if (h.magnitude > 3) go = h.normalized * .7f; }
            else
            {
                Vector3 to = at - p; to.y = 0; to.Normalize(); Vector3 side = Vector3.Cross(Vector3.up, to) * circle; bool mine = busy.Contains(this); if (!mine && busy.Count < 2 && wait <= 0) { busy.Add(this); mine = true; }
                go = d > (mine ? 1.5f : Runner ? 7 : 5) ? to : mine ? Vector3.zero : side * .5f - to * (d < 3 ? .8f : 0); if (mine && d < (Runner ? 3.2f : 1.9f) && wait <= 0) { state = 1; since = 0; hit = false; heavy = !Runner && Random.value < .3f; act = heavy ? Act.Heavy : Random.value < .5f ? Act.Light : Act.Light2; Sound.Play(Runner ? "runner" : "wight", p, .7f, Random.Range(.9f, 1.1f)); }
                Yaw = Mathf.MoveTowardsAngle(Yaw, Heading(p, at), 260 * dt);
            }
            foreach (var o in All) if (o != this && o is Prowler q && q.Alive) { Vector3 away = p - q.transform.position; away.y = 0; float m = away.magnitude; if (m < 1.7f && m > .01f) go += away / m * (1.7f - m); }
            if (prey == null && go.sqrMagnitude > .01f) Yaw = Mathf.MoveTowardsAngle(Yaw, Heading(Vector3.zero, go), 200 * dt); vel = Vector3.Lerp(vel, go * top, 1 - Mathf.Exp(-7 * dt)); speed = vel.magnitude; p = March.Slide(p + vel * dt, Radius, false); if (p.y < 0) p.y = 0; transform.position = Land.On(p); transform.rotation = Quaternion.Euler(0, Yaw, 0); aim = prey != null ? prey.Centre : p + Fore * 8 + Vector3.up; Show(speed, dt, 0);
        }
        bool heavy;
        void Show(float speed, float dt, float down)
        {
            if (Runner) { transform.rotation = Quaternion.identity; beast.Tick(transform.position, Yaw, vel, aim, state == 1 ? since < .4f ? -1 : 1 : stun > 0 ? -.6f : 0, state == 1 ? 1 : .15f, 0, down, 0, down * 60, dt); } else man.Pose(!Alive ? Act.Fallen : stun > 0 ? Act.Hurt : state == 1 ? act : Act.None, !Alive ? dead : stun > 0 ? 0 : heavy ? since * .78f : since * .58f, speed, dt);
        }
        Actor Seek() { Actor best = null; float s = prey != null ? 46 : 27; foreach (var a in All) if (!a.Foe && a.Open && (a is Knight || a is Walker w && w.Mine && w.Manned)) { float d = Flat(a.transform.position, transform.position); if (d < s) { s = d; best = a; } } return best; }
        public override void Hit(Strike s)
        {
            if (!Alive) return; float d = s.Damage * (stun > 0 ? 1.8f : 1); Hp = Mathf.Max(0, Hp - d); Flinch(); Fx.Blood(s.At, 1.3f); if (s.Bolt) Sound.Play("hit_flesh", s.At, .5f); if (s.By is Knight || s.By is Walker w && w.Mine) Game.Tally(d, Centre, false); poise += s.Poise; if (prey == null) { prey = Seek(); home = transform.position; } if (poise > (Runner ? 14 : 26) && stun <= 0) { poise = 0; stun = .55f; state = 0; Release(); vel = (transform.position - s.From).normalized * 5; vel.y = 0; }
            if (Hp <= 0) { Release(); state = 0; dead = 0; Fx.Blood(Centre, 2); Sound.Play(Runner ? "runner" : "wight", transform.position, .8f, .75f); Game.Killed(this, s.By); }
        }
    }
}
