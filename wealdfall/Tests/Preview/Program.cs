// Exports the game's real geometry so it can be looked at without the Unity Editor, and checks the land.
using System; using System.Collections.Generic; using System.IO; using UnityEngine; using Wealdfall;
static class Program
{
    static List<float> buf = new();
    static void Emit(Sculpt s, Vector3 p, Quaternion q, float k = 1)
    {
        for (int i = 0; i < s.V.Count; i += 3) foreach (int j in new[] { 0, 2, 1 })
        {
            var a = p + q * (s.V[i + j] * k); var n = q * s.N[i + j]; var c = s.C[i + j];
            buf.AddRange(new[] { a.x, a.y, -a.z, n.x, n.y, -n.z, c.r, c.g, c.b, c.a, s.K[i + j] + (1 / k - 1) * .02f }); // the fraction tells the viewer how Unity's object-space texturing is scaled
        }
    }
    static HashSet<string> want; static bool Want(string n) => want == null || want.Contains(n);
    static void Save(string f) { var b = new byte[buf.Count * 4]; Buffer.BlockCopy(buf.ToArray(), 0, b, 0, b.Length); File.WriteAllBytes(f, b); Console.WriteLine($"{Path.GetFileName(f)}: {buf.Count / 33} tris"); buf.Clear(); }
    static Quaternion Yaw(float a) => Quaternion.Euler(0, a, 0);

    static void Legs(LegSpec[] legs, Vector3 body, Quaternion q, float k, float stride, Func<LegSpec, int, Sculpt> bone, Func<LegSpec, Sculpt> foot)
    {
        for (int i = 0; i < legs.Length; i++)
        {
            var l = legs[i]; var hip = body + q * (l.Hip * k); var f = body + q * ((l.Rest + new Vector3(0, 0, (l.Group % 2 == 0 ? 1 : -1) * stride)) * k); f = Land.On(f);
            var pole = q * l.Pole; var ankle = f + (l.Meta > 0 ? new Vector3(0, l.Meta * .86f * k, 0) - q * new Vector3(0, 0, l.Meta * .5f * k) : new Vector3(0, .3f * k, 0));
            var knee = Ik.Knee(hip, ankle, l.Upper * k, l.Lower * k, pole, out var end, out var bend);
            Emit(bone(l, 0), hip, Quaternion.LookRotation(knee - hip, bend), k); Emit(bone(l, 1), knee, Quaternion.LookRotation(end - knee, bend), k);
            if (l.Meta > 0) Emit(bone(l, 2), end, Quaternion.LookRotation(f - end, bend), k);
            Emit(foot(l), f, q, k);
        }
    }
    static void Walker(int kind, Vector3 at, float yaw, int hue, params WeaponKind[] arms)
    {
        var w = Models.Walkers[kind]; var q = Yaw(yaw); var p = Land.On(at, w.Clearance);
        Emit(Models.WalkerBody((WalkerKind)kind, Models.Heraldry[hue]), p, q); foreach (var h in w.Wheels) Emit(h.Sail ? Models.Rotor(h.R, Models.Heraldry[hue]) : Models.Gear(h.R), p + q * h.At, q * h.Turn(17)); for (int i = 0; i < arms.Length && i < w.Mounts.Length; i++) if (arms[i] != WeaponKind.None) { var m = p + q * w.Mounts[i]; float turn = w.Mounts[i].z < -4 ? 180 : Math.Sign(w.Mounts[i].x) * 22; Emit(Models.WeaponBase(arms[i]), m, q, w.MountScale); Emit(Models.WeaponHead(arms[i]), m + new Vector3(0, Models.Weapons[(int)arms[i]].Pivot * w.MountScale, 0), q * Quaternion.Euler(-5, turn, 0), w.MountScale); } Person(p + q * w.Helm, yaw, 0, hue);
        Legs(w.Legs, p, q, 1, .8f, (l, i) => Models.WoodBone(i == 0 ? l.Upper : l.Lower, l.Thick, i == 1), l => Models.WoodFoot(l.Thick));
    }
    static void Person(Vector3 p, float yaw, int look, int hue)
    {
        var q = Yaw(yaw); var c = look == 1 ? new Color(.2f, .19f, .17f) : Models.Heraldry[hue]; void Part(string n, float x, float y, float z, Quaternion r) => Emit(Models.Person(n, look, c), p + q * new Vector3(x, y, z), q * r);
        var id = Quaternion.identity; Part("torso", 0, .95f, 0, id); Part("head", 0, 1.57f, 0, id); Part("cloak", 0, 1.52f, -.2f, id);
        for (int d = -1; d <= 1; d += 2) { Part("upperarm", d * .33f, 1.45f, 0, Quaternion.Euler(-20, 0, d * 12)); Part("forearm", d * .39f, 1.17f, .1f, Quaternion.Euler(-60, 0, 0)); Part("thigh", d * .12f, .92f, 0, Quaternion.Euler(d * 14, 0, 0)); Part("shin", d * .12f, .5f, -d * .1f, id); }
        if (look != 2) { Part("sword", .39f, 1.02f, .38f, Quaternion.Euler(-35, -8, 0)); Part("shield", -.45f, 1.1f, .36f, Quaternion.Euler(0, -18, 0)); } else Part("staff", .4f, 1.05f, .36f, Quaternion.Euler(-90, 0, 0));
    }
    static void Beast(BeastSpec b, Vector3 at, float yaw, float open = 16)
    {
        float k = b.Scale; var q = Yaw(yaw); var p = Land.On(at, b.Hip * k); Emit(Beasts.Body(b), p, q, k);
        Legs(b.Legs, p, q, k, 1.4f, (l, i) => Beasts.Bone(b, i == 0 ? l.Upper : i == 1 ? l.Lower : l.Meta, l.Thick, i), l => Beasts.Foot(b, l.Thick));
        var pos = p + q * (b.NeckRoot * k); var rot = q * Quaternion.Euler(b.NeckPitch, 0, 0); float len = b.NeckLen / b.NeckSegs * k;
        for (int i = 0; i < b.NeckSegs; i++) { Emit(Beasts.Neck(b, i), pos, rot, k); pos += rot * new Vector3(0, 0, len); rot *= Quaternion.Euler(-b.NeckPitch * .5f / b.NeckSegs, 3, 0); }
        rot = rot * Quaternion.Euler(-b.NeckPitch * .5f + 6, 0, 0); Emit(Beasts.Head(b, false), pos, rot, k); Emit(Beasts.Head(b, true), pos, rot * Quaternion.Euler(open, 0, 0), k);
        pos = p + q * (b.TailRoot * k); rot = q * Quaternion.Euler(-4, 0, 0); len = b.TailLen / b.TailSegs * k;
        for (int i = 0; i < b.TailSegs; i++) { Emit(Beasts.Tail(b, i), pos, rot, k); pos += rot * new Vector3(0, 0, -len); rot *= Quaternion.Euler(i < b.TailSegs / 2 ? 1 : -3, 5, 0); }
    }
    static void Ground(float cx, float cz, float r)
    {
        int c0 = (int)((cx - r) / 4), c1 = (int)((cx + r) / 4), d0 = (int)((cz - r) / 4), d1 = (int)((cz + r) / 4);
        void T(float ax, float az, float bx, float bz, float ex, float ez) { var s = new[] { (ax, az), (bx, bz), (ex, ez) }; foreach (int j in new[] { 0, 2, 1 }) { var (x, z) = s[j]; var n = Land.Normal(x, z); var c = Land.Tint(x, z); buf.AddRange(new[] { x, Land.Height(x, z), -z, n.x, n.y, -n.z, c.r, c.g, c.b, 0, n.y < .8f ? 1 : 5 }); } }
        for (int j = d0; j < d1; j++) for (int i = c0; i < c1; i++) { float x = i * 4, z = j * 4; if (Math.Max(Math.Abs(x), Math.Abs(z)) > 695) continue; T(x, z, x, z + 4, x + 4, z); T(x + 4, z, x, z + 4, x + 4, z + 4); }
    }
    static void Grass(float cx, float cz, float r, int n)
    {
        var g = new System.Random(4); for (int i = 0; i < n; i++) { float x = cx + (float)(g.NextDouble() * 2 - 1) * r, z = cz + (float)(g.NextDouble() * 2 - 1) * r; if (g.NextDouble() > Land.Grass(x, z)) continue; var p = Land.On(x, z); var c = Land.Tint(x, z); var nn = Land.Normal(x, z); float h = .45f + (float)g.NextDouble() * .65f, a = (float)g.NextDouble() * 6.28f, w = .05f, ox = MathF.Cos(a) * w, oz = MathF.Sin(a) * w, lx = (float)g.NextDouble() * .5f;
            foreach (var (px, py, pz, t) in new[] { (x - ox, p.y, z - oz, 0f), (x + lx, p.y + h, z + .2f, 1f), (x + ox, p.y, z + oz, 0f) }) buf.AddRange(new[] { px, py, -pz, nn.x, nn.y, -nn.z, c.r, c.g, c.b, t, 9 }); }
    }
    static void Mountains()
    {
        const int A = 512, R = 72; void V(int a, int r) { float t = r / (float)R, rad = 640 + t * t * 1500; double an = Math.PI * 2 * a / A; float x = (float)Math.Cos(an) * rad, z = (float)Math.Sin(an) * rad, y = r == 0 ? 20 : Land.Mountain(x, z); var n = Land.MountainNormal(x, z); var c = Land.PeakTint(y, n.y); buf.AddRange(new[] { x, y, -z, n.x, n.y, -n.z, c.r, c.g, c.b, 0, 6 }); }
        for (int a = 0; a < A; a++) for (int r = 0; r < R; r++) { V(a, r); V(a, r + 1); V(a + 1, r); V(a + 1, r); V(a, r + 1); V(a + 1, r + 1); }
    }
    static void Scatter(float cx, float cz, float r, float keepOut) { foreach (var s in Scenery.Trees()) if (!(Math.Abs(s.P.x - cx) < keepOut && s.P.z < cz + 24 && s.P.z > cz - 230) && Math.Abs(s.P.x - cx) < r && Math.Abs(s.P.z - cz) < r) Emit(Models.Tree(s.Kind), s.P, Yaw(s.Yaw), s.Scale); foreach (var s in Scenery.Ruins()) if (Math.Abs(s.P.x - cx) < r * 2 && Math.Abs(s.P.z - cz) < r * 2) Emit(Models.Ruin(s.Kind, s.Seed), s.P, Yaw(s.Yaw), s.Scale); foreach (var s in Scenery.Remnants()) if ((keepOut == 0 || s.P.z > cz + 30) && Math.Abs(s.P.x - cx) < r && Math.Abs(s.P.z - cz) < r) Emit(Models.Grim(s.Kind, s.Seed % 3), s.P, Yaw(s.Yaw), s.Scale); }
    static void Main(string[] a)
    {
        string o = a[0]; want = a.Length > 1 ? new(a[1].Split(',')) : null; Land.Build(); File.WriteAllBytes(o + "/detail.bin", Textures.Detail()); var z = Vector3.zero;
        float flat = 0; foreach (var s in Land.Sites) flat = Math.Max(flat, Math.Abs(Land.Height(s.X, s.Z) - s.Height)); if (flat > .3f) throw new Exception("site not level: " + flat);
        if (Want("budget"))
        {
            int T(Sculpt q) => q.V.Count / 3; foreach (var b in new[] { Beasts.Raptor, Beasts.Giants[2], Beasts.Giants[0], Beasts.Giants[1] }) { int n = T(Beasts.Body(b)) + T(Beasts.Head(b, true)) + T(Beasts.Head(b, false)); for (int i = 0; i < b.NeckSegs; i++) n += T(Beasts.Neck(b, i)); for (int i = 0; i < b.TailSegs; i++) n += T(Beasts.Tail(b, i)); foreach (var l in b.Legs) n += T(Beasts.Bone(b, l.Upper, l.Thick, 0)) + T(Beasts.Bone(b, l.Lower, l.Thick, 1)) + T(Beasts.Foot(b, l.Thick)); Console.WriteLine($"ground tris {b.Name,-16}{n}"); }
            for (int i = 0; i < 6; i++) { var w = Models.Walkers[i]; Console.WriteLine($"ground tris {w.Name,-16}{T(Models.WalkerBody((WalkerKind)i, Models.Heraldry[0])) + w.Legs.Length * (T(Models.WoodBone(4, .4f, true)) + T(Models.WoodBone(4, .4f, false)) + T(Models.WoodFoot(.4f)))} mounts {w.Mounts.Length}"); } return;
        }
        // --- roster on open ground
        var c = Land.Arenas[0]; if (Want("vharn")) { c = Land.Arenas[0]; Ground(c.X, c.Z, 380); Mountains(); Grass(c.X, c.Z, 95, 260000); Scatter(c.X, c.Z, 380, 0); Beast(Beasts.Giants[0], new Vector3(c.X + 8, 0, c.Z), -165, 34); Walker(1, new Vector3(c.X - 24, 0, c.Z - 24), 50, 0); Person(Land.On(c.X - 9, c.Z - 41), 20, 0, 0); Save(o + "/vharn.bin"); }
        if (Want("ossuar")) { c = Land.Arenas[1]; Ground(c.X, c.Z, 380); Mountains(); Grass(c.X, c.Z, 100, 260000); Scatter(c.X, c.Z, 380, 0); Beast(Beasts.Giants[1], new Vector3(c.X, 0, c.Z), 140); Walker(4, new Vector3(c.X + 40, 0, c.Z - 24), -50, 1); Save(o + "/ossuar.bin"); }
        if (Want("eldrith")) { c = Land.Arenas[2]; Ground(c.X, c.Z, 380); Mountains(); Grass(c.X, c.Z, 90, 240000); Scatter(c.X, c.Z, 380, 0); Beast(Beasts.Giants[2], new Vector3(c.X, 0, c.Z), 200); Walker(2, new Vector3(c.X - 8, 0, c.Z - 32), 10, 2); Save(o + "/eldrith.bin"); }
        void Stage() { c = Land.Arenas[1]; Ground(c.X, c.Z, 380); Mountains(); Grass(c.X, c.Z - 25, 110, 330000); Scatter(c.X, c.Z, 380, 130); }
        Vector3 At(float x, float z = 0) => new Vector3(c.X + x, 0, c.Z + z); void Folk(float x, float z, int hue) => Person(Land.On(At(x, z).x, At(x, z).z), 170 + hue * 9, 0, hue);
        if (Want("walkers")) { Stage(); float[] at = { -70, -57, -40, -20, 12, 58 }; for (int i = 0; i < 6; i++) Walker(i, At(at[i], i > 3 ? 12 : 0), 212, i); for (int i = 0; i < 6; i++) Folk(at[i] - (i > 3 ? 14 : 5), i > 3 ? -4 : -7, i); Save(o + "/walkers.bin"); }
        if (Want("small")) { Stage(); float[] at = { -17, -8, 5, 20 }; for (int i = 0; i < 4; i++) { Walker(i, At(at[i]), 210, i); Folk(at[i] - 3.6f, -6, i); } Save(o + "/small.bin"); }
        if (Want("big")) { Stage(); Walker(4, At(-19), 215, 4); Walker(5, At(24, 6), 206, 1); Walker(2, At(1, -12), 210, 2); Folk(-4, -16, 0); Save(o + "/big.bin"); }
        if (Want("armed")) { Stage(); const WeaponKind N = WeaponKind.None, B = WeaponKind.Ballista, M = WeaponKind.Mangonel, C = WeaponKind.Cinderspout, G = WeaponKind.Gravehook, R = WeaponKind.Runelamp; Walker(2, At(-13), 210, 2); Walker(2, At(0), 210, 2, B, C, R); Walker(3, At(16), 212, 1, M, B, G, B); for (int i = 1; i < 6; i++) { var g = Land.On(At(-14 + i * 4.6f, -15).x, At(0, -15).z); Emit(Models.WeaponBase((WeaponKind)i), g, Yaw(215), 1.15f); Emit(Models.WeaponHead((WeaponKind)i), g + new Vector3(0, Models.Weapons[i].Pivot * 1.15f, 0), Quaternion.Euler(-6, 215, 0), 1.15f); } Folk(-16, -15, 0); Save(o + "/armed.bin"); }
        if (Want("runner")) { Stage(); Console.WriteLine("ground " + Land.Height(c.X, c.Z)); Beast(Beasts.Raptor, At(-.6f), 226, 26); Beast(Beasts.Raptor, At(4.6f, 5f), 205, 12); Beast(Beasts.Raptor, At(-3.6f, 3.4f), 240, 18); Folk(1.5f, -.4f, 0); Save(o + "/runner.bin"); }
        for (int i = 0; i < 3; i++) { var b = Beasts.Giants[i]; if (Want("at_" + b.Name.ToLower())) { Stage(); Beast(b, At(0), i == 1 ? 232 : 224, 26); Folk(i == 1 ? -20 : -9, -12, i); Save(o + "/at_" + b.Name.ToLower() + ".bin"); } }
        if (Want("beasts")) { Stage(); for (int i = 0; i < 3; i++) Beast(Beasts.Raptor, At(-62 + i * 3.2f, -8 + i * 2), 200 + i * 14, 20); Beast(Beasts.Giants[2], At(-43), 214); Beast(Beasts.Giants[0], At(-10), 214, 30); Beast(Beasts.Giants[1], At(48, 24), 222); Folk(-65, -9, 0); Folk(-31, -9, 1); Folk(4, -8, 2); Save(o + "/beasts.bin"); }
        if (Want("mega")) { Stage(); Beast(Beasts.Giants[1], At(-30, 10), 140); Walker(5, At(38, 4), 214, 1, WeaponKind.Mangonel, WeaponKind.Ballista, WeaponKind.Ballista, WeaponKind.Gravehook, WeaponKind.Gravehook, WeaponKind.Cinderspout, WeaponKind.Cinderspout); Folk(6, -20, 0); Save(o + "/mega.bin"); }
        if (Want("abbey")) { Ground(0, 0, 500); Mountains(); Grass(-10, -50, 110, 300000); Scatter(0, 0, 420, 0); for (int i = 0; i < 6; i++) Emit(Models.Tent(Models.Heraldry[i], i), Land.On(-26 + (i % 3) * 9, -30 - (i / 3) * 12), Yaw(i * 40)); Emit(Models.Shrine(), Land.On(0, -34), Yaw(180)); Walker(1, new Vector3(16, 0, -52), 200, 0); Walker(3, new Vector3(30, 0, -34), 215, 1); Walker(2, new Vector3(-36, 0, -52), 160, 2); for (int i = 0; i < 4; i++) Person(Land.On(-4 + i * 2.4f, -44 - (i % 2) * 2), i * 80, i == 0 ? 0 : 2, i); Save(o + "/abbey.bin"); }
        // --- turntable: everything on foot
        if (Want("foot")) { float gx = 70, gz = -330; Ground(gx, gz, 60); Person(Land.On(gx - 2, gz), 160, 0, 0); Person(Land.On(gx, gz), 180, 1, 0); Person(Land.On(gx + 2, gz), 200, 2, 3); Beast(Beasts.Raptor, new Vector3(gx + 5, 0, gz), 215); for (int i = 0; i < 3; i++) Emit(Models.Resource(i), Land.On(gx - 6 + i * 5, gz + 6), Yaw(30)); Emit(Models.Grave(), Land.On(gx - 4.5f, gz + 1), Yaw(180)); Save(o + "/foot.bin"); }
    }
}
