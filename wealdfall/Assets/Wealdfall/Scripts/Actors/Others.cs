using UnityEngine;

namespace Wealdfall
{
    /// <summary>A computer-run traveller, always labelled as one. Wanders between shrines, fights beside you, and joins your party if asked.</summary>
    public sealed class Pilgrim
    {
        static readonly string[] names = { "Osric", "Maud", "Wystan", "Edda", "Corbin", "Isolde" }; public readonly Walker Walker; public readonly string Name; public bool Party; public string Saying = ""; public float SayFor; readonly int index; Vector3 goal; float think, dodge, back, chat; Actor foe; Humanoid rig; Transform seat;
        public Pilgrim(int i)
        {
            index = i; Name = names[i % names.Length]; WalkerKind[] ks = { WalkerKind.Palfrey, WalkerKind.Rook, WalkerKind.Bastion, WalkerKind.Steeple, WalkerKind.Palfrey, WalkerKind.Rook }; WeaponKind B = WeaponKind.Ballista, R = WeaponKind.Runelamp, M = WeaponKind.Mangonel; var s = Land.Sites[(i + 1) % Land.Sites.Length]; int hue = (i * 2 + 1) % 6;
            Walker = Walker.Make(ks[i % 6], hue, new[] { i % 3 == 0 ? R : B, i % 2 == 0 ? M : B, B }, new Vector3(s.X + 24 + i * 9, 0, s.Z + 40), i * 60); Walker.Manned = true; Walker.Title = Name; Walker.Might = .55f; Walker.Level = 3 + i; seat = Art.Empty("Pilgrim", Walker.transform, Vector3.zero); rig = new Humanoid(seat, 2, hue); goal = Walker.transform.position; chat = 20 + i * 23;
        }
        public void Say(string t) { Saying = t; SayFor = 6; }
        public void Tick(float dt)
        {
            var w = Walker; SayFor -= dt; seat.position = w.Helm; seat.rotation = Quaternion.Euler(0, w.Yaw, 0); rig.Pose(Act.Pilot, 0, 0, dt); if (w.Wrecked) { back += dt; if (back > 25) { back = 0; w.Place(new Vector3(Land.Sites[0].X + 30 + index * 8, 0, 44), 180); w.Restore(); } w.Step(dt, goal, null); return; }
            if (w.Hp < w.Max && foe == null) w.Hp = Mathf.Min(w.Max, w.Hp + w.Max * .02f * dt); think -= dt; dodge -= dt; Vector3 p = w.transform.position, you = Game.YourPlace; if ((chat -= dt) < 0) { chat = 70 + index * 17; if (Actor.Flat(p, you) < 45 && foe == null) { int n = 1 + Random.Range(0, 8); Say(Lines.Pilgrim[n - 1]); if (Actor.Flat(p, you) < 25) Sound.Say("pilgrim_" + n); } }
            if (think <= 0) { think = 1.1f; foe = null; float best = 130; foreach (var a in Actor.All) if (a.Foe && a.Open && !(a is Giant g && !g.Awake)) { float d = Actor.Flat(a.transform.position, p); if (d < best) { best = d; foe = a; } } if (Party) goal = you + Quaternion.Euler(0, 140 + index * 80, 0) * Vector3.forward * (18 + w.Radius); else if (Actor.Flat(p, goal) < 16) { var s = Land.Sites[Random.Range(0, Land.Sites.Length)]; goal = new Vector3(s.X + Random.Range(-30, 30), 0, s.Z + Random.Range(26, 48)); } }
            Vector3 wish = goal - p; wish.y = 0; float far = wish.magnitude; bool run = Party && far > 60; wish = far > 9 ? wish / far * (Party ? Mathf.Clamp01(far / 30) : .5f) : Vector3.zero; Vector3 aim = p + w.Fore * 60; bool shoot = false; w.Guarding = false;
            if (foe != null)
            {
                aim = foe is Giant g ? g.Weak + Random.insideUnitSphere * 4 : foe.Centre; float d = Actor.Flat(p, foe.transform.position) - foe.Radius; shoot = d < 105; Vector3 to = (foe.transform.position - p).normalized; to.y = 0; Vector3 around = Vector3.Cross(Vector3.up, to) * (index % 2 == 0 ? 1 : -1); if (Actor.Flat(foe.transform.position, Party ? you : p) < 120) wish = around * .7f + to * Mathf.Clamp((d - 52) / 30, -1, 1);
                if (foe is Giant b && dodge <= 0 && b.Since > .4f && (b.Doing == Move.Stomp || b.Doing == Move.Bite || b.Doing == Move.Charge || b.Doing == Move.Special) && d < 40) { dodge = 2.2f; if (Random.value < .55f) w.Leap(); else w.Guarding = true; }
            }
            w.Drive(wish, run, dt); w.Aim(aim, foe, shoot, dt); w.Step(dt, aim, foe);
        }
    }

    /// <summary>Another player, drawn from what the relay tells us.</summary>
    public sealed class Warden
    {
        public readonly WardenInfo Who; public Walker Walker; public WardenState State; public string Saying = ""; public float SayFor; readonly Transform body; readonly Humanoid rig; float since, heard; byte seq; bool any; public Vector3 At => State.Mode == 1 && Walker != null ? Walker.transform.position : body.position; public float Yaw => State.Mode == 1 && Walker != null ? Walker.Yaw : body.eulerAngles.y;
        public Warden(WardenInfo who) { Who = who; body = new GameObject("Warden " + who.Id).transform; rig = new Humanoid(body, 0, who.Hue); rig.Show(false); Refit(); }
        public void Refit() { Fit.Unpack(Who.Walker, out var kind, out var arms); if (Walker != null && Walker.Kind == kind) { Walker.Refit(arms); return; } var at = Walker != null ? Walker.transform.position : Land.On(0, 60); float yaw = Walker != null ? Walker.Yaw : 0; if (Walker != null) Object.Destroy(Walker.gameObject); Walker = Walker.Make(kind, Who.Hue, arms, at, yaw, true); Walker.Title = Who.Name; }
        public void Hear(in WardenState s) { if (!any) { any = true; body.position = new Vector3(s.X, s.Y, s.Z); Walker.Place(new Vector3(s.WX, 0, s.WZ), s.WYaw); rig.Show(true); } if (s.Seq != seq) { seq = s.Seq; since = 0; } State = s; heard = 0; Walker.Level = s.Level; }
        public void Tick(float dt)
        {
            if (!any) return; since += dt; heard += dt; SayFor -= dt; bool pilot = State.Mode == 1; Walker.Manned = pilot; Walker.Hp = pilot ? Mathf.Max(1, State.Hp * Walker.Max) : Walker.Hp; Walker.Follow(new Vector3(State.WX, 0, State.WZ), State.WYaw, dt); Vector3 to = pilot ? Walker.Helm : new Vector3(State.X, State.Y, State.Z), p = body.position; float speed = pilot ? 0 : Actor.Flat(to, p) * 8;
            body.position = pilot || (to - p).sqrMagnitude > 900 ? to : Vector3.Lerp(p, to, 1 - Mathf.Exp(-9 * dt)); body.rotation = Quaternion.Slerp(body.rotation, Quaternion.Euler(0, State.Yaw, 0), 1 - Mathf.Exp(-10 * dt)); var act = State.Mode == 2 ? Act.Fallen : pilot ? Act.Pilot : State.Act <= (byte)Act.Plunge ? (Act)State.Act : Act.None; rig.Pose(act, since, Mathf.Min(speed, 9), dt);
            Walker.Aim(Walker.Centre + Quaternion.Euler(0, State.Yaw, 0) * Vector3.forward * 90, null, pilot && State.Act == Fit.Firing && heard < 1, dt);
        }
        public void Remove() { Object.Destroy(body.gameObject); Object.Destroy(Walker.gameObject); }
    }

    /// <summary>Packs a walker and its weapons into the one number the relay passes around.</summary>
    public static class Fit
    {
        public const byte Firing = 100; const int Base = 6;
        public static int Pack(WalkerKind kind, WeaponKind[] arms) { int n = 0; for (int i = 6; i >= 0; i--) n = n * Base + (arms != null && i < arms.Length ? (int)arms[i] : 0); return n * Base + (int)kind; }
        public static void Unpack(int n, out WalkerKind kind, out WeaponKind[] arms) { n = Mathf.Clamp(n, 0, Relay.MaxFit); kind = (WalkerKind)(n % Base); n /= Base; arms = new WeaponKind[7]; for (int i = 0; i < 7; i++) { arms[i] = (WeaponKind)(n % Base); n /= Base; } }
    }
}
