using System;
using System.Collections.Generic;
using UnityEngine;
using Random = UnityEngine.Random;

namespace Wealdfall
{
    /// <summary>What is kept between sittings.</summary>
    [Serializable]
    public sealed class Save
    {
        public string Name = "Warden", Host = "127.0.0.1"; public int Hue, Timber = 4, Iron = 3, Bloom, Tithe, Vigor, Endurance, Might, Walker = 2, Owned = 1 << 2, Lit, Slain, Quest, Count, LastShrine, LostTithe, Deaths; public float LostX, LostZ;
        public int[] Fits = { 0, 1, 2 + 6, 3, 4, 5 }; // Fit.Pack per walker; the Steeple starts with one ballista at its prow
        public int Level => 1 + Vigor + Endurance + Might; public int Price => Mathf.RoundToInt(110 * Mathf.Pow(1.17f, Level - 1));
        public static Save Load() { var s = new Save(); try { string j = PlayerPrefs.GetString("save", ""); if (j != "") JsonUtility.FromJsonOverwrite(j, s); } catch (Exception) { s = new Save(); } if (s.Fits == null || s.Fits.Length != 6) s.Fits = new Save().Fits; for (int i = 0; i < 6; i++) s.Fits[i] = Mathf.Clamp(s.Fits[i], 0, Relay.MaxFit) / 6 * 6 + i; s.Walker = Mathf.Clamp(s.Walker, 0, 5); s.Hue = Mathf.Clamp(s.Hue, 0, 5); return s; }
        public void Keep() { PlayerPrefs.SetString("save", JsonUtility.ToJson(this)); PlayerPrefs.Save(); }
    }

    public enum Page { None, Title, Pause, Shrine, Rig, Map }

    /// <summary>Starts itself in any scene, owns the rules, and keeps the march, the party and the network in step.</summary>
    public sealed class Game : MonoBehaviour
    {
        public const int Port = 7777; public static Game I; public static Save Save = new Save();
        public static bool Playing, Ready; public static Knight You; public static Walker Mount; public static Page Open = Page.Title; public static readonly List<Pilgrim> Pilgrims = new List<Pilgrim>(); public static readonly Dictionary<int, Warden> Wardens = new Dictionary<int, Warden>();
        public static bool Piloting => You != null && You.Ride != null; public static bool Online => net != null && net.Connected; public static bool Leads => !Online || net.Lead; public static bool Hosting => relay != null; public static double MarchTime => Online ? net.MarchTime : clock; public static bool Safe => Open == Page.Shrine || spare > 0;
        public static Vector3 YourPlace => Mount != null && Piloting ? Mount.transform.position : You != null ? You.transform.position : Vector3.zero; public static int Party => Wardens.Count + 1;
        static NetClient net; static Relay relay; static double clock; static float spare, fallen, recall, lampWait, saveWait, mending; static bool joining; static readonly float[] returns = new float[3], share = { 1, 1, 1 }; static readonly int[] lives = { 1, 1, 1 };
        sealed class CampState { public readonly List<Prowler> Foes = new List<Prowler>(); public bool Here; public float Back; } static CampState[] camps; int stage;

        [RuntimeInitializeOnLoadMethod(RuntimeInitializeLoadType.AfterSceneLoad)]
        static void Boot() { if (I != null) return; var g = new GameObject("Wealdfall"); DontDestroyOnLoad(g); I = g.AddComponent<Game>(); g.AddComponent<Hud>(); }

        void Awake() { Save = Save.Load(); Playing = Ready = false; Open = Page.Title; Application.runInBackground = true; Input.multiTouchEnabled = true; UnityEngine.Screen.sleepTimeout = SleepTimeout.NeverSleep; }
        /// <summary>One piece of the world per frame, so the title can say what it is doing.</summary>
        void Raise()
        {
            switch (stage++)
            {
                case 0: foreach (var c in Camera.allCameras) Destroy(c.gameObject); foreach (var l in FindObjectsOfType<Light>()) Destroy(l.gameObject); Quality.Init(); Art.Init(); Sound.Init(); Hud.Note = "Raising the hills"; break;
                case 2: March.Build(); Hud.Note = "Lighting the sky"; break;
                case 3: CameraRig.Build(); Heavens.Build(); Fx.Build(); Quality.Meadow = new GameObject("Meadow").AddComponent<Meadow>(); Quality.Set(Quality.Tier); Hud.Note = "Waking the old beasts"; break;
                case 4: case 5: case 6: Giant.Make(stage - 5); break;
                case 7: for (int i = 0; i < (Quality.Tier == 0 ? 3 : 5); i++) Pilgrims.Add(new Pilgrim(i)); Hud.Note = "Calling the pilgrims"; break;
                case 8: camps = new CampState[Scenery.Camps.Length]; for (int i = 0; i < camps.Length; i++) camps[i] = new CampState(); You = Knight.Make(Save.Hue, new Vector3(4, 0, -44)); You.gameObject.SetActive(false); foreach (bool runner in new[] { true, false }) Destroy(Prowler.Make(runner, new Vector3(0, 0, -300), 0, 0).gameObject); /* builds their meshes now, not mid-fight */ Ready = true; Hud.Note = ""; Sound.Music("music_march"); break;
            }
        }

        // ---------------------------------------------------------------- starting and leaving
        public static void Begin() { Enter(); if (Save.Quest == 0) { Say("intro_1"); Say("intro_2"); Say("intro_3"); } }
        public static void Host() { try { var r = new Relay(Port); r.Start(); relay = r; Join("127.0.0.1"); } catch (Exception) { Hud.Toast("Could not open the march", "Port " + Port + " is already in use"); relay = null; } }
        public static void Join(string host) { Save.Host = host; Save.Keep(); if (net == null) net = new NetClient(); joining = true; Hud.Note = "Looking for the march"; net.Connect(host, Port, Save.Name, FitNow, Save.Hue); }
        static int FitNow => Save.Fits[Save.Walker];
        static void Enter()
        {
            Playing = true; Open = Page.None; Hud.Note = ""; if (You.Hue != Save.Hue) { Destroy(You.gameObject); You = Knight.Make(Save.Hue, Vector3.zero); } You.gameObject.SetActive(true); Stats(); var p = March.Shrines[Save.LastShrine]; You.Rise(p + new Vector3(0, 0, -7), 0); You.Title = Save.Name; Raise(Save.Walker, p + new Vector3(16, 0, -14)); CameraRig.Face(20); spare = 3; Grade.Fade = 1;
        }
        public static void Leave()
        {
            Save.Keep(); if (You.Ride != null) You.Dismount(); You.gameObject.SetActive(false); Unplug(); foreach (var c in camps) Clear(c); Playing = false; Open = Page.Title; Sound.Music("music_march");
        }
        static void Unplug() { net?.Close(); relay?.Stop(); relay = null; joining = false; foreach (var w in Wardens.Values) w.Remove(); Wardens.Clear(); }
        void OnApplicationQuit() { Save.Keep(); Unplug(); }
        void OnApplicationPause(bool away) { if (away) Save.Keep(); }
        void OnDestroy() { if (I == this) { Unplug(); I = null; } }

        public static void Stats() { You.Level = Save.Level; You.Max = 100 + Save.Vigor * 14; You.Hp = Mathf.Min(You.Hp, You.Max); You.MaxStamina = 100 + Save.Endurance * 9; You.Might = 1 + Save.Might * .09f; if (Mount != null) { Mount.Might = 1 + Save.Might * .05f; Mount.Max = Mount.Spec.Hp * (1 + Save.Vigor * .04f); } }
        /// <summary>Sets a walker down beside you, whole.</summary>
        static void Raise(int kind, Vector3 at)
        {
            if (Mount != null) Destroy(Mount.gameObject); Save.Walker = kind; Fit.Unpack(Save.Fits[kind], out var k, out var arms); at = March.Slide(at, Models.Walkers[kind].Radius + 2, false); Mount = Walker.Make(k, Save.Hue, arms, at, Actor.Heading(at, You.transform.position)); Mount.Mine = true; Stats(); Mount.Hp = Mount.Max; Fx.Rune(Mount.Centre, 5); if (Online) net.Refit(FitNow);
        }

        // ---------------------------------------------------------------- the frame
        void Update()
        {
            float dt = Mathf.Min(Time.deltaTime, .05f); Sound.Tick(); Quality.Tick(); if (!Ready) { Raise(); return; }
            Pad.Captured = !Playing || Open != Page.None || Hud.Typing; Pad.Tick(); clock += Time.deltaTime; Voices(); Network(); bool lockIt = Playing && Open == Page.None && !Hud.Typing && !Pad.Touching && Application.isFocused; if (Cursor.lockState == CursorLockMode.Locked != lockIt) { Cursor.lockState = lockIt ? CursorLockMode.Locked : CursorLockMode.None; Cursor.visible = !lockIt; }
            Grade.Hurt = Mathf.Max(0, Grade.Hurt - dt * 1.3f); spare -= dt; recall -= dt; for (int i = 0; i < 3; i++) if (!Online && returns[i] > 0 && (returns[i] -= dt) <= 0) { share[i] = 1; lives[i]++; Giant.Known[i].SetHealth(1, lives[i], false); }
            if (Playing) Play(dt); else { Grade.Fade = Mathf.MoveTowards(Grade.Fade, 0, dt * .7f); Grade.Drain = 0; } foreach (var g in Giant.Known) g.Tick(dt); foreach (var p in Pilgrims) p.Tick(dt); foreach (var w in Wardens.Values) w.Tick(dt); Lamps(dt); CameraRig.I.Tick(dt);
        }
        void Play(float dt)
        {
            if (Pad.Down(Verb.Menu)) Open = Open == Page.None ? Page.Pause : Page.None; else if (Pad.Down(Verb.Map)) Open = Open == Page.Map ? Page.None : Open == Page.None ? Page.Map : Open; if (Pad.Down(Verb.Chat) && Open == Page.None) Hud.StartTyping();
            Prompt(); You.Tick(dt); Vector3 aim = CameraRig.Aim; if (You.Ride == null) { Mount.Manned = false; Mount.Drive(Vector3.zero, false, dt); Mount.Aim(Mount.Centre + Mount.Fore * 60, null, false, dt); } Mount.Step(dt, You.Lock is Giant g ? g.Weak : You.Lock != null ? You.Lock.Centre : aim, You.Lock ?? CameraRig.AimedAt); Mend(dt); Camps(dt);
            float want = !You.Alive && fallen < 1.4f ? 1 : 0; Grade.Fade = Mathf.MoveTowards(Grade.Fade, want, dt * (want > 0 ? 1.1f : .6f)); Grade.Drain = Mathf.MoveTowards(Grade.Drain, !You.Alive ? .6f : You.Hp < You.Max * .25f ? .3f : 0, dt); if (!You.Alive && (fallen -= dt) <= 0) Wake();
            if (You.Ride == null && Save.LostTithe > 0 && Actor.Flat(You.transform.position, new Vector3(Save.LostX, 0, Save.LostZ)) < 2.6f) { Earn(Save.LostTithe); Hud.Toast("Tithe recovered", ""); Save.LostTithe = 0; Sound.Ui("quest"); Fx.Rune(You.Centre, 3); }
            if ((saveWait -= dt) <= 0) { saveWait = 20; Save.Keep(); }
            float wind = Piloting ? .35f + Mount.Speed * .02f : .3f; Sound.Ambience("wind_loop", wind); Vector3 at = YourPlace; if (Save.LostTithe > 0 && Random.value < dt * 4) Fx.Ember(Land.On(Save.LostX, Save.LostZ, .4f));
            if (Online) { var s = new WardenState { X = You.transform.position.x, Y = You.transform.position.y, Z = You.transform.position.z, Yaw = Piloting ? CameraRig.Yaw : You.Yaw, WX = Mount.transform.position.x, WZ = Mount.transform.position.z, WYaw = Mount.Yaw, Mode = (byte)(!You.Alive ? 2 : Piloting ? 1 : 0), Act = Piloting ? Pad.Held(Verb.Strike) ? Fit.Firing : (byte)Act.Pilot : (byte)You.Doing, Seq = You.Seq, Hp = Piloting ? Mount.Hp / Mount.Max : You.Hp / You.Max, Level = Save.Level }; net.Send(s); if (net.Lead) foreach (var b in Giant.Known) net.Pose(b.Share()); }
        }
        static void Lamps(float dt) { if ((lampWait -= dt) > 0) return; lampWait = .3f; var l = Heavens.Glows; l.Clear(); for (int i = 0; i < March.Shrines.Count; i++) if (i == 0 || (Save.Lit >> i & 1) != 0) { var p = March.Shrines[i] + Vector3.up * 2.4f; l.Add(new Vector4(p.x, p.y, p.z, 20)); } foreach (var a in Actor.All) if (a is Walker w && !w.Wrecked && (w.Manned || w.Mine)) { var p = w.Centre; l.Add(new Vector4(p.x, p.y, p.z, -(3 + w.Radius * 1.2f))); } }

        // ---------------------------------------------------------------- what F does
        public static string Hint = ""; static Action act;
        static void Offer(string text, Action what) { if (act != null) return; Hint = text; act = what; }
        void Prompt()
        {
            Hint = ""; act = null; if (!You.Alive || Open != Page.None) return; Vector3 p = YourPlace; bool up = Piloting; float pad = up ? Mount.Radius : 0;
            if (!up) foreach (var g in Giant.Known) if (g.Helpless && g.Near(p) < 5.5f) { var t = g; Offer("Strike its heart", () => You.Execute(t)); }
            for (int i = 0; i < March.Shrines.Count; i++) if (Actor.Flat(p, March.Shrines[i]) < 5.2f + pad) { int n = i; Offer((Save.Lit >> i & 1) != 0 ? "Rest at the shrine" : "Light the shrine", () => Rest(n)); }
            Gather node = null; float best = 3.4f + pad * 1.6f; foreach (var n in March.Nodes) if (n.Ready) { float d = Actor.Flat(p, n.transform.position); if (d < best) { best = d; node = n; } } if (node != null) Offer((up ? "Haul in " : "Gather ") + Gather.Names[node.Kind], () => Take(node));
            foreach (var q in Pilgrims) if (Actor.Flat(p, q.Walker.transform.position) < 12 + pad + q.Walker.Radius) { var o = q; if (q.Party) { if (!up) Offer("Part ways with " + q.Name, () => { o.Party = false; o.Say("Another day, then."); }); } else if (Companions < 2) Offer("Ask " + q.Name + " to march with you", () => { o.Party = true; o.Say("Aye. Lead on, warden."); Sound.Ui("quest"); }); }
            if (up) { if (act == null) { act = () => You.Dismount(); if (Mount.Speed < 1 && Foe == null && You.Lock == null) Hint = "Climb down"; } } else
            {
                float d = Actor.Flat(p, Mount.transform.position) - Mount.Radius; if (d < 5) { if (Mount.Wrecked) Offer("Rebuild your walker  (4 timber, 2 iron)", Rebuild); else { Offer("Climb up", () => You.Mount(Mount)); if (Pad.Down(Verb.Skill)) { Open = Page.Rig; Sound.Ui("ui"); } } } else if (d > 28 && recall <= 0 && !Mount.Wrecked) Offer("Call your walker", Call);
            }
            if (Pad.Down(Verb.Use) && act != null) act();
        }
        public static bool NearWalker => You != null && !Piloting && Mount != null && !Mount.Wrecked && Actor.Flat(You.transform.position, Mount.transform.position) - Mount.Radius < 5;
        static int Companions { get { int n = 0; foreach (var p in Pilgrims) if (p.Party) n++; return n; } }
        static void Call() { recall = 8; Vector3 p = You.transform.position - CameraRig.Flat(Vector2.up) * (8 + Mount.Radius); Mount.Place(March.Slide(p, Mount.Radius, true), CameraRig.Yaw); Fx.Rune(Mount.Centre, 5); Sound.Play("mend", p, .8f, .7f); }
        static void Take(Gather n) { n.Take(); int got = n.Kind == 2 ? 1 : 2 + Random.Range(0, 2); if (n.Kind == 0) Save.Timber += got; else if (n.Kind == 1) Save.Iron += got; else Save.Bloom += got; Hud.Gain("+" + got + " " + Gather.Names[n.Kind]); Sound.Play("gather", n.transform.position); Fx.Dust(n.transform.position); if (Save.Quest == 1) Check(); }
        static void Rebuild() { if (Save.Timber < 4 || Save.Iron < 2) { Hud.Gain("Not enough timber and iron"); return; } Save.Timber -= 4; Save.Iron -= 2; Mount.Hp = Mount.Max * .5f; Fx.Rune(Mount.Centre, 6); Sound.Play("mend", Mount.transform.position); }
        public static void MendWalker() { if (mending > 0 || Mount.Wrecked || Mount.Hp >= Mount.Max) return; if (Save.Timber < 2) { Hud.Gain("Mending needs 2 timber"); return; } mending = 2; Mount.Mending = 2; }
        static void Mend(float dt) { if (mending <= 0) return; if (Mount.Mending <= 0) { mending = 0; Hud.Gain("Mending broken off"); return; } mending -= dt; Mount.Mending = Mathf.Max(.01f, mending); if (mending <= 0) { Mount.Mending = 0; Save.Timber -= 2; Mount.Hp = Mathf.Min(Mount.Max, Mount.Hp + Mount.Max * .35f); Fx.Rune(Mount.Centre, 4); Sound.Play("mend", Mount.transform.position); } }

        // ---------------------------------------------------------------- shrines and the workshop
        static void Rest(int i)
        {
            bool first = (Save.Lit >> i & 1) == 0; Save.Lit |= 1 << i; Save.LastShrine = i; if (You.Ride != null) You.Dismount(); You.Hp = You.Max; You.Draughts = You.MaxDraughts; if (Mount.Wrecked || Actor.Flat(Mount.transform.position, March.Shrines[i]) > 60) Raise(Save.Walker, March.Shrines[i] + new Vector3(16, 0, -14)); Mount.Restore();
            foreach (var c in camps) if (!c.Here) c.Back = 0; Fx.Rune(March.Shrines[i] + Vector3.up * 2, 4); Sound.Play("shrine", March.Shrines[i]); if (first) { Hud.Toast("Shrine lit", Land.Sites[i].Name); Say("shrine_lit"); if (Save.Quest == 0) Advance(); } else { Open = Page.Shrine; Say(Random.value < .5f ? "shrine_rest_" + Random.Range(1, 4) : "keeper_" + Random.Range(1, 5)); } Save.Keep();
        }
        public static void Travel(int i) { Save.LastShrine = i; Open = Page.None; Vector3 p = March.Shrines[i]; You.Rise(p + new Vector3(0, 0, -7), 0); Raise(Save.Walker, p + new Vector3(16, 0, -14)); CameraRig.Face(20); Grade.Fade = 1; spare = 2; Sound.Play("shrine", p); foreach (var q in Pilgrims) if (q.Party) q.Walker.Place(p + new Vector3(-18, 0, -20), 0); }
        public static bool Upgrade(int which) { if (Save.Tithe < Save.Price) return false; Save.Tithe -= Save.Price; if (which == 0) Save.Vigor++; else if (which == 1) Save.Endurance++; else Save.Might++; Stats(); You.Hp = You.Max; Mount.Hp = Mount.Max; Sound.Ui("levelup"); if (Save.Quest == 4) Advance(); Save.Keep(); return true; }
        public static int Felled { get { int n = 0; for (int i = 0; i < 3; i++) n += Save.Slain >> i & 1; return n; } }
        public static bool Owns(int kind) => (Save.Owned >> kind & 1) != 0;
        /// <summary>Buys a walker, or changes to one you own.</summary>
        public static bool Choose(int kind) { var w = Models.Walkers[kind]; if (!Owns(kind)) { if (Save.Tithe < w.Cost || Felled < w.Slain) return false; Save.Tithe -= w.Cost; Save.Owned |= 1 << kind; Sound.Ui("levelup"); } if (kind != Save.Walker) Raise(kind, March.Shrines[Save.LastShrine] + new Vector3(18, 0, -18)); Save.Keep(); return true; }
        public static bool Affords(WeaponKind k) { var w = Models.Weapons[(int)k]; return Save.Timber >= w.Timber && Save.Iron >= w.Iron && Save.Bloom >= w.Bloom; }
        /// <summary>Builds a weapon onto a mount. What was there is broken up for half its worth.</summary>
        public static bool Install(int mount, WeaponKind k)
        {
            var arms = (WeaponKind[])Mount.Arms.Clone(); if (mount < 0 || mount >= arms.Length || arms[mount] == k) return false; var old = Models.Weapons[(int)arms[mount]]; var w = Models.Weapons[(int)k]; if (!Affords(k)) return false;
            Save.Timber += old.Timber / 2 - w.Timber; Save.Iron += old.Iron / 2 - w.Iron; Save.Bloom += old.Bloom / 2 - w.Bloom; arms[mount] = k; Mount.Refit(arms); Save.Fits[Save.Walker] = Fit.Pack(Mount.Kind, arms); if (Online) net.Refit(FitNow); Fx.Sparks(Mount.Centre, 2); Sound.Ui("mend"); if (Save.Quest == 2 && k != WeaponKind.None) Advance(); Save.Keep(); return true;
        }

        // ---------------------------------------------------------------- camps
        static void Clear(CampState c) { foreach (var f in c.Foes) if (f != null) Destroy(f.gameObject); c.Foes.Clear(); c.Here = false; }
        void Camps(float dt)
        {
            Vector3 p = YourPlace; for (int i = 0; i < camps.Length; i++)
            {
                var c = camps[i]; var s = Scenery.Camps[i]; float d = Actor.Flat(p, s.P); if (c.Back > 0) c.Back -= dt; if (!c.Here && d < 130 && c.Back <= 0) { c.Here = true; for (int k = 0; k < s.Seed; k++) { float a = k * 6.283f / s.Seed; c.Foes.Add(Prowler.Make(s.Kind == 1 || s.Kind == 2 && k % 2 == 1, s.P + new Vector3(Mathf.Cos(a) * 5, 0, Mathf.Sin(a) * 5), i, i * 7 + k)); } } else if (c.Here && d > 190) Clear(c);
                if (!c.Here) continue; for (int k = c.Foes.Count - 1; k >= 0; k--) { var f = c.Foes[k]; if (f.Gone) { Destroy(f.gameObject); c.Foes.RemoveAt(k); } else f.Tick(dt); } if (c.Foes.Count == 0) { c.Here = false; c.Back = 300; }
            }
        }

        // ---------------------------------------------------------------- things that happen
        public static void Hurt(float k) { Grade.Hurt = Mathf.Min(1, Grade.Hurt + .35f + k * 2); CameraRig.Shake(.3f + k, CameraRig.I.transform.position); }
        public static void WalkerLost() { mending = 0; Hud.Toast("Walker lost", "Rebuild it, or rest at a shrine"); Say("walker_lost"); if (You.Ride != null) You.Dismount(true); }
        public static void Fell() { fallen = 5.2f; Save.Deaths++; Hud.Toast("Fallen", ""); Sound.Ui("fallen"); Say("fallen_" + Random.Range(1, 5)); if (Save.Tithe > 0) { Save.LostTithe = Save.Tithe; Save.LostX = You.transform.position.x; Save.LostZ = You.transform.position.z; Save.Tithe = 0; } Save.Keep(); }
        static void Wake() { Vector3 p = March.Shrines[Save.LastShrine]; You.Rise(p + new Vector3(0, 0, -7), 0); Mount.Restore(); Mount.Place(p + new Vector3(16, 0, -14), 200); CameraRig.Face(20); Grade.Fade = 1; spare = 2.5f; foreach (var c in camps) Clear(c); }
        public static void Earn(int n) { Save.Tithe += n; Hud.Gain("+" + n + " tithe"); }
        public static void Tally(float d, Vector3 at, bool head) => Hud.Number(d, at, head);
        public static void Killed(Prowler p, Actor by) { if (!(by is Knight || by is Walker w && w.Mine)) return; Earn(Mathf.RoundToInt((p.Runner ? 34 : 46) * (1 + p.Level * .25f))); if (Save.Quest == 3 || Save.Quest >= 9) { Save.Count++; Check(); } }
        public static void HitGiant(int i, float damage, int life)
        {
            if (Online) { net.HitGiant(i, damage, life); return; } var g = Giant.Known[i]; if (life != g.Life || share[i] <= 0) return; share[i] = Mathf.Max(0, share[i] - damage / g.Max); bool dead = share[i] <= 0; if (dead) returns[i] = Relay.GiantReturn; g.SetHealth(share[i], g.Life, dead);
        }
        static bool Close(Giant g) => Playing && Actor.Flat(YourPlace, g.transform.position) < 210;
        public static Giant Foe { get { Giant b = null; float d = 210; if (Playing) foreach (var g in Giant.Known) if (g != null && g.Awake) { float f = Actor.Flat(YourPlace, g.transform.position); if (f < d) { d = f; b = g; } } return b; } }
        public static void GiantWoke(Giant g) { if (!Close(g)) return; string n = g.Spec.Name.ToLowerInvariant(); Sound.Music("music_" + n); Say(n + "_wakes"); Hud.Toast(g.Title, Beasts.Giants[g.Index].Size); }
        public static void GiantSlept(Giant g) { if (!Online) { share[g.Index] = 1; g.SetHealth(1, g.Life, false); } if (Foe == null) Sound.Music("music_march"); }
        public static void GiantToppled(Giant g) { if (Close(g)) { Say("giant_toppled"); Hud.Toast("Toppled", "Climb down and strike its heart"); } }
        public static void GiantFell(Giant g)
        {
            if (!Close(g)) return; bool first = (Save.Slain >> g.Index & 1) == 0; Save.Slain |= 1 << g.Index; Hud.Toast(g.Spec.Name + " is slain", first ? "The march breathes easier" : ""); Earn(first ? g.Spec.Tithe : g.Spec.Tithe / 3); Save.Bloom += 3; Say(g.Spec.Name.ToLowerInvariant() + "_falls"); Sound.Music("music_march"); Check(); if (Save.Slain == 7 && first) Say("march_free"); Save.Keep();
        }

        // ---------------------------------------------------------------- the road through the game
        public static string Task { get { switch (Save.Quest)
            {
                case 0: return "Light the shrine at Candlewick Abbey"; case 1: return $"Gather timber {Mathf.Min(Save.Timber, 8)}/8 and iron {Mathf.Min(Save.Iron, 6)}/6"; case 2: return "Build a weapon onto your walker"; case 3: return $"Clear the roads of wights and runners {Save.Count}/3"; case 4: return "Spend tithe at a shrine to grow stronger";
                case 5: return "Slay Eldrith in the Briar Close"; case 6: return "Slay Vharn at the Gatefall"; case 7: return "Slay Ossuar on Reliquary Field"; case 8: return "The march is free"; default: return $"Bounty: put down wights and runners {Save.Count}/12";
            } } }
        /// <summary>Where the current task is, if it is anywhere in particular.</summary>
        public static bool TaskAt(out Vector3 at) { at = Vector3.zero; if (Save.Quest == 0) { at = March.Shrines[0]; return true; } if (Save.Quest == 3) { float b = 1e9f; for (int i = 0; i < camps.Length; i++) { float d = Actor.Flat(YourPlace, Scenery.Camps[i].P); if (camps[i].Back <= 0 && d < b) { b = d; at = Scenery.Camps[i].P; } } return b < 1e9f; } if (Save.Quest >= 5 && Save.Quest <= 7) { var a = Land.Arenas[Save.Quest == 5 ? 2 : Save.Quest == 6 ? 0 : 1]; at = new Vector3(a.X, 0, a.Z); return true; } return false; }
        static void Advance() { Save.Quest++; Save.Count = 0; Sound.Ui("quest"); Hud.Fresh = 6; Check(); }
        static void Check()
        {
            int q = Save.Quest; if (q == 1 && Save.Timber >= 8 && Save.Iron >= 6 || q == 3 && Save.Count >= 3 || q == 5 && (Save.Slain & 4) != 0 || q == 6 && (Save.Slain & 1) != 0 || q == 7 && (Save.Slain & 2) != 0) { Earn(q < 5 ? 120 : 300); Advance(); } else if (q == 8) { Save.Quest = 9; Save.Count = 0; } else if (q >= 9 && Save.Count >= 12) { Earn(900); Save.Count = 0; Sound.Ui("quest"); }
        }

        // ---------------------------------------------------------------- voices, one after another
        static readonly Queue<string> speech = new Queue<string>(); static float quiet; public static string Subtitle = "";
        public static void Say(string id) { if (Lines.All.ContainsKey(id) && speech.Count < 4) speech.Enqueue(id); }
        static void Voices() { quiet -= Time.deltaTime; if (quiet > 0 || Sound.Speaking) return; Subtitle = ""; if (speech.Count == 0) return; string id = speech.Dequeue(); Subtitle = Lines.All[id]; Sound.Say(id); quiet = 1.6f + Subtitle.Length * .055f; }

        // ---------------------------------------------------------------- other wardens
        public static void Chat(string text) { if (text.Trim() == "") return; if (Online) net.Chat(text); else Hud.Heard(Save.Name, text); }
        static void Network()
        {
            if (net == null) return; int n = 0; while (n++ < 200 && net.TryNext(out var e)) switch (e.Kind)
            {
                case NetKind.Status: if (net.Connected) { joining = false; Enter(); Hud.Toast("You join the march", ""); } else { bool was = Playing; if (joining) { relay?.Stop(); relay = null; } joining = false; Hud.Note = e.Text; foreach (var w in Wardens.Values) w.Remove(); Wardens.Clear(); if (was) { relay?.Stop(); relay = null; Hud.Toast("The march is lost", e.Text); for (int i = 0; i < 3; i++) { share[i] = Giant.Known[i].Hp > 0 ? 1 : 0; returns[i] = share[i] > 0 ? 0 : 60; lives[i] = Giant.Known[i].Life; } } } break;
                case NetKind.Joined: if (Wardens.TryGetValue(e.Id, out var old)) { old.Who.Walker = e.Who.Walker; old.Refit(); } else { Wardens[e.Id] = new Warden(e.Who); Hud.Heard("", e.Who.Name + " joins the march"); } break;
                case NetKind.Left: if (Wardens.TryGetValue(e.Id, out var gone)) { Hud.Heard("", gone.Who.Name + " leaves the march"); gone.Remove(); Wardens.Remove(e.Id); } break;
                case NetKind.State: if (Wardens.TryGetValue(e.Id, out var who)) who.Hear(e.State); break;
                case NetKind.Chat: if (Wardens.TryGetValue(e.Id, out var by)) { by.Saying = e.Text; by.SayFor = 6; Hud.Heard(by.Who.Name, e.Text); } else if (e.Id == net.MyId) Hud.Heard(Save.Name, e.Text); break;
                case NetKind.GiantHp: Giant.Known[e.Giant].SetHealth(e.Hp, e.Life, e.Slain); break;
                case NetKind.GiantPose: if (!net.Lead) Giant.Known[e.Giant].Obey(e.Pose); break;
            }
        }
    }
}
