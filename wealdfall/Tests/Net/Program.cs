// End-to-end checks: a real Relay and real NetClients over loopback sockets.
//   dotnet run --project Tests/Net
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Globalization;
using System.Linq;
using System.Net;
using System.Net.Sockets;
using System.Text;
using System.Threading;
using Wealdfall;

static class Program
{
    static int _failed, _passed;

    static void Check(string what, bool ok)
    {
        if (ok) _passed++; else _failed++;
        Console.WriteLine((ok ? "PASS  " : "FAIL  ") + what);
    }

    static bool Until(Func<bool> done, double seconds = 4)
    {
        var w = Stopwatch.StartNew();
        while (w.Elapsed.TotalSeconds < seconds) { if (done()) return true; Thread.Sleep(3); }
        return done();
    }

    static int FreePort()
    {
        var l = new TcpListener(IPAddress.Loopback, 0);
        l.Start();
        int port = ((IPEndPoint)l.LocalEndpoint).Port;
        l.Stop();
        return port;
    }

    /// A NetClient plus everything it has been told.
    sealed class Player : IDisposable
    {
        public readonly NetClient Net = new NetClient();
        public readonly List<NetEvent> Log = new List<NetEvent>();
        public Player(int port, string name, int walker = 0, int hue = 0, string host = "127.0.0.1", bool wait = true)
        {
            Net.Connect(host, port, name, walker, hue);
            // Lead is the last line of the greeting, so after it the roster and giants are in.
            if (wait && !Until(() => Saw(e => e.Kind == NetKind.Lead))) throw new Exception(name + " could not join: " + Status);
        }
        public void Pull() { while (Net.TryNext(out var e)) Log.Add(e); }
        public bool Saw(Func<NetEvent, bool> f) { Pull(); return Log.Any(f); }
        public int Tally(Func<NetEvent, bool> f) { Pull(); return Log.Count(f); }
        public NetEvent Giant(int g) { Pull(); return Log.Last(e => e.Kind == NetKind.GiantHp && e.Giant == g); }
        public string Status { get { Pull(); return Log.LastOrDefault(e => e.Kind == NetKind.Status)?.Text; } }
        public void Dispose() { Net.Close(); }
    }

    /// A bare socket for misbehaving with.
    sealed class Raw : IDisposable
    {
        public readonly Socket S = new Socket(AddressFamily.InterNetwork, SocketType.Stream, ProtocolType.Tcp);
        readonly StringBuilder _got = new StringBuilder();
        public Raw(int port, string hello = null, int buffer = 0)
        {
            if (buffer > 0) S.ReceiveBufferSize = buffer;
            S.Connect(IPAddress.Loopback, port);
            if (hello != null) { Say(hello); if (!Until(() => Got("\nA\t"))) throw new Exception("raw join failed"); }
        }
        public void Say(string line) { Bytes(Encoding.UTF8.GetBytes(line + "\n")); }
        public void Bytes(byte[] b) { try { S.Send(b); } catch (SocketException) { } }
        public string Read()
        {
            var b = new byte[65536];
            try { while (S.Poll(0, SelectMode.SelectRead)) { int n = S.Receive(b); if (n == 0) break; _got.Append(Encoding.UTF8.GetString(b, 0, n)); } }
            catch (SocketException) { }
            return _got.ToString();
        }
        public bool Got(string s) { return Read().Contains(s); }
        /// The relay hung up on us.
        public bool Dropped { get { Read(); try { return S.Poll(0, SelectMode.SelectRead) && S.Receive(new byte[1]) == 0; } catch (SocketException) { return true; } } }
        public void Dispose() { S.Close(); }
    }

    static bool Near(double a, double b, double eps = 0.002) { return Math.Abs(a - b) < eps; }

    static int Main()
    {
        CultureInfo.DefaultThreadCurrentCulture = CultureInfo.CurrentCulture = Commas(); // numbers must not follow the locale
        foreach (var part in new Action[] { Roster, States, Chatting, Giants, Return, Leading, Clock, Hostile, Hogs, Stalls, Crowd, Unreachable, Stopping })
        {
            Console.WriteLine("-- " + part.Method.Name);
            try { part(); } catch (Exception e) { Check(part.Method.Name + " threw " + e, false); }
        }
        Check("no client threads leaked", Until(() => Volatile.Read(ref NetClient.LiveThreads) == 0, 8));
        Console.WriteLine($"{_passed} passed, {_failed} failed");
        return _failed == 0 ? 0 : 1;
    }

    static CultureInfo Commas()
    {
        var c = (CultureInfo)CultureInfo.InvariantCulture.Clone();
        c.NumberFormat.NumberDecimalSeparator = ",";
        c.NumberFormat.NumberGroupSeparator = ".";
        c.NumberFormat.NegativeSign = "~";
        return c;
    }

    static void With(Action<Relay, int> body)
    {
        int port = FreePort();
        var r = new Relay(port);
        r.Start();
        try { body(r, port); } finally { r.Stop(); }
    }

    static void Roster() => With((r, port) =>
    {
        using var a = new Player(port, "Aldric", 1, 3, "localhost");
        using var b = new Player(port, "  <b>Bryn\t O'Dell-Ashwood the Long</b> ", 2, 5);
        Check("ids are assigned, clients connected", a.Net.Connected && b.Net.Connected && a.Net.MyId == 1 && b.Net.MyId == 2);
        Check("newcomer hears the roster", b.Saw(e => e.Kind == NetKind.Joined && e.Who.Id == 1 && e.Who.Name == "Aldric" && e.Who.Walker == 1 && e.Who.Hue == 3));
        Check("others hear the newcomer, name sanitised", Until(() => a.Saw(e => e.Kind == NetKind.Joined && e.Who.Id == 2 && e.Who.Name == "bBryn O'Dell-Ashwo" && e.Who.Walker == 2 && e.Who.Hue == 5)));
        Check("nobody is told about themselves", !a.Saw(e => e.Kind == NetKind.Joined && e.Id == 1) && !b.Saw(e => e.Kind == NetKind.Joined && e.Id == 2));
        a.Net.Refit(987654); Check("a refit reaches the others", Until(() => b.Saw(e => e.Kind == NetKind.Joined && e.Who.Id == 1 && e.Who.Walker == 987654)));
        Check("all giants reported at full health", Enumerable.Range(0, 3).All(g => b.Giant(g).Hp == 1 && b.Giant(g).Life == 1 && !b.Giant(g).Slain));
        Check("Count is 2", r.Count == 2);
        b.Net.Close(); b.Net.Close();
        Check("leave is announced", Until(() => a.Saw(e => e.Kind == NetKind.Left && e.Id == 2)) && r.Count == 1);
        Check("Close resets the client", !b.Net.Connected && !b.Net.Lead && b.Net.MyId == 0 && !b.Net.TryNext(out _));
        b.Log.Clear();
        b.Net.Connect("127.0.0.1", port, "???", 0, 0);
        Check("same client can rejoin, empty name falls back", Until(() => b.Net.Connected && a.Saw(e => e.Kind == NetKind.Joined && e.Id == 3 && e.Who.Name == "Warden")));
        a.Net.Connect("127.0.0.1", port, "Aldric", 0, 0);
        Check("Connect while connected replaces the old seat", Until(() => a.Net.MyId == 4 && r.Count == 2));
    });

    static void States() => With((r, port) =>
    {
        using var a = new Player(port, "A");
        using var b = new Player(port, "B");
        var s = new WardenState { Id = 99, X = 1.25f, Y = -2.5f, Z = 5000, Yaw = 270.125f, WX = -3, WZ = 4, WYaw = -1.5f, Mode = 1, Act = 7, Seq = 255, Hp = 0.625f, Level = 12 };
        a.Net.Send(s);
        NetEvent got = null;
        Check("state arrives", Until(() => { b.Pull(); return (got = b.Log.LastOrDefault(e => e.Kind == NetKind.State)) != null; }));
        var t = got?.State ?? default;
        Check("state is intact, id is the sender's, position clamped", t.Id == 1 && got.Id == 1 && t.X == 1.25f && t.Y == -2.5f && t.Z == 800 && t.Yaw == 270.125f
            && t.WX == -3 && t.WZ == 4 && t.WYaw == -1.5f && t.Mode == 1 && t.Act == 7 && t.Seq == 255 && t.Hp == 0.625f && t.Level == 12);
        Check("sender does not hear itself", !a.Saw(e => e.Kind == NetKind.State));

        int before = b.Tally(e => e.Kind == NetKind.State);
        var w = Stopwatch.StartNew();
        while (w.ElapsedMilliseconds < 1500) { s.X += 0.01f; a.Net.Send(s); Thread.Sleep(4); }
        Thread.Sleep(150);
        int n = b.Tally(e => e.Kind == NetKind.State) - before;
        Check($"calling Send every frame settles near 29/s ({n / 1.5:0}/s)", n >= 25 && n <= 50);

        using var raw = new Raw(port, "H\t1\t0\t0\tFlood");
        for (int i = 0; i < 400; i++) raw.Say("S\t1\t1\t1\t1\t1\t1\t1\t0\t0\t0\t1\t1");
        Thread.Sleep(400);
        n = b.Tally(e => e.Kind == NetKind.State && e.Id == 3);
        Check($"relay limits a flood of states ({n} of 400)", n > 5 && n < 50);
    });

    static void Chatting() => With((r, port) =>
    {
        using var a = new Player(port, "A");
        using var b = new Player(port, "B");
        a.Net.Chat("Hold the ridge! Ælf 🐉");
        Check("chat reaches everyone, sender included", Until(() => b.Saw(Said("Hold the ridge! Ælf 🐉")) && a.Saw(Said("Hold the ridge! Ælf 🐉"))));
        a.Net.Chat(" \u0001\t\r\n ");
        using var raw = new Raw(port, "H\t1\t0\t0\tRaw");
        raw.Say("C\tone\ttwo\u0007\u001b[31m\u202e three\r");
        Check("control and bidi characters stripped", Until(() => b.Saw(Said("onetwo[31m three"))));
        raw.Say("C\t" + new string('x', 400));
        Check("chat cut to 160", Until(() => b.Saw(Said(new string('x', 160)))));
        for (int i = 0; i < 30; i++) raw.Say("C\tspam" + i);
        Thread.Sleep(300);
        int n = b.Tally(e => e.Kind == NetKind.Chat && e.Text.StartsWith("spam"));
        Check($"chat spam limited ({n} of 30)", n >= 1 && n <= 4);
        Check("blank chat is not sent", !b.Saw(e => e.Kind == NetKind.Chat && e.Text == ""));
        Func<NetEvent, bool> Said(string t) => e => e.Kind == NetKind.Chat && e.Text == t;
    });

    static void Giants() => With((r, port) =>
    {
        using var a = new Player(port, "A");
        a.Net.HitGiant(0, 520, 1);
        Check("a solo hit takes its share", Until(() => Near(a.Giant(0).Hp, 1 - 520 / Relay.GiantMax[0])));
        using var b = new Player(port, "B");
        Check("fraction is preserved when a second warden joins", Near(b.Giant(0).Hp, 1 - 520 / Relay.GiantMax[0]));
        b.Net.HitGiant(0, 99999, 1);
        double want = 1 - 520 / Relay.GiantMax[0] - 600 / (Relay.GiantMax[0] * 1.6);
        Check("hit clamped to 600, max scaled for two, both told", Until(() => Near(a.Giant(0).Hp, want) && Near(b.Giant(0).Hp, want)));
        b.Net.HitGiant(0, float.NaN, 1); b.Net.HitGiant(0, -50, 1); b.Net.HitGiant(7, 50, 1); b.Net.HitGiant(0, 300, 2); b.Net.HitGiant(0, 300, 0);
        Thread.Sleep(200);
        Check("NaN, negative, unknown giant and wrong life ignored", Near(a.Giant(0).Hp, want) && b.Net.Connected);
        Check("other giants untouched", a.Giant(1).Hp == 1 && a.Giant(2).Hp == 1);
        using var raw = new Raw(port, "H\t1\t0\t0\tRaw");
        for (int i = 0; i < 200; i++) raw.Say("D\t1\t1\t1");
        Thread.Sleep(300);
        double landed = (1 - a.Giant(1).Hp) * Relay.GiantMax[1] * 2.2;
        Check($"hit flood limited ({landed:0} of 200)", landed > 10 && landed < 40);
    });

    static void Return()
    {
        int port = FreePort();
        var r = new Relay(port) { ReturnAfter = 1.2 };
        r.Start();
        using var a = new Player(port, "A");
        using var b = new Player(port, "B");
        for (int i = 0; i < 20; i++) { a.Net.HitGiant(2, 600, 1); b.Net.HitGiant(2, 600, 1); } // 24000 against 10080
        Check("giant is slain for everyone", Until(() => a.Giant(2).Slain && b.Giant(2).Slain && a.Giant(2).Hp == 0));
        Check("slain is announced once", a.Tally(e => e.Kind == NetKind.GiantHp && e.Giant == 2 && e.Slain) == 1);
        using (var late = new Player(port, "Late")) Check("late joiner sees it down", late.Giant(2).Slain && late.Giant(2).Life == 1);
        Check("giant returns whole with the next life", Until(() => a.Giant(2).Life == 2 && a.Giant(2).Hp == 1 && !a.Giant(2).Slain));
        Thread.Sleep(1100); // let the hit allowance recover
        a.Net.HitGiant(2, 600, 1);
        Thread.Sleep(200);
        Check("blow from the last life is ignored", a.Giant(2).Hp == 1);
        a.Net.HitGiant(2, 600, 2);
        Check("blow for the new life lands", Until(() => a.Giant(2).Hp < 1));
        r.Stop();
    }

    static void Leading() => With((r, port) =>
    {
        using var a = new Player(port, "A");
        using var b = new Player(port, "B");
        using var c = new Player(port, "C");
        Check("lowest id leads", a.Net.Lead && !b.Net.Lead && !c.Net.Lead && c.Saw(e => e.Kind == NetKind.Lead && e.Id == 1));
        var p = new GiantPose { Giant = 1, X = 10.5f, Z = -20.25f, Yaw = 1.5f, Phase = 2, Move = 3, Seq = 4, TX = 9999, TZ = 6 };
        a.Net.Pose(p);
        NetEvent got = null;
        Check("lead's pose reaches the others", Until(() => { b.Pull(); return (got = b.Log.LastOrDefault(e => e.Kind == NetKind.GiantPose)) != null; }) && Until(() => c.Saw(e => e.Kind == NetKind.GiantPose)));
        var q = got?.Pose ?? default;
        Check("pose is intact and clamped", got?.Giant == 1 && q.Giant == 1 && q.X == 10.5f && q.Z == -20.25f && q.Yaw == 1.5f && q.Phase == 2 && q.Move == 3 && q.Seq == 4 && q.TX == 800 && q.TZ == 6);
        Check("lead does not hear its own pose", !a.Saw(e => e.Kind == NetKind.GiantPose));
        using (var raw = new Raw(port, "H\t1\t0\t0\tPretender"))
        {
            raw.Say("P\t0\t1\t1\t1\t1\t1\t1\t1\t1");
            Thread.Sleep(200);
            Check("pose from anyone else is ignored", !a.Saw(e => e.Kind == NetKind.GiantPose) && !b.Saw(e => e.Kind == NetKind.GiantPose && e.Giant == 0));
        }
        a.Net.Close();
        Check("next lowest takes over", Until(() => b.Net.Lead) && !c.Net.Lead && Until(() => c.Saw(e => e.Kind == NetKind.Lead && e.Id == 2)));
        b.Net.Pose(p);
        Check("new lead's pose is accepted", Until(() => c.Tally(e => e.Kind == NetKind.GiantPose) == 2));
        using var d = new Player(port, "D");
        Check("a newcomer does not take the lead", b.Net.Lead && !d.Net.Lead);
    });

    static void Clock() => With((r, port) =>
    {
        using var a = new Player(port, "A");
        Thread.Sleep(300);
        using var b = new Player(port, "B");
        double worst = 0, last = 0;
        bool forwards = true;
        for (int i = 0; i < 300; i++)
        {
            double t = b.Net.MarchTime;
            forwards &= t >= last; last = t;
            if (i > 100) worst = Math.Max(worst, Math.Abs(t - a.Net.MarchTime));
            Thread.Sleep(5);
        }
        Check($"clocks agree across clients ({worst * 1000:0.0} ms) and never run backwards", worst < 0.05 && forwards);
        Check("clock counts from the relay's start", last > 1 && last < 10);
    });

    static void Hostile() => With((r, port) =>
    {
        using var a = new Player(port, "A");
        var rng = new Random(7);
        for (int i = 0; i < 40; i++)
            using (var raw = new Raw(port))
            {
                var junk = new byte[rng.Next(1, 4000)];
                rng.NextBytes(junk);
                raw.Bytes(junk);
            }
        using (var raw = new Raw(port)) { raw.Say("GET / HTTP/1.1"); Check("a non-player is hung up on", Until(() => raw.Dropped)); }
        using (var raw = new Raw(port)) { raw.Say("H\t2\t0\t0\tNew"); Check("wrong version is told why", Until(() => raw.Got("X\t")) && Until(() => raw.Dropped)); }
        foreach (var hello in new[] { "H\t1\t1679616\t0\tX", "H\t1\t0\t-1\tX", "H\t1\t0", "H\t1\tNaN\t0\tX", "" })
            using (var raw = new Raw(port)) { raw.Say(hello); Check("bad hello refused: " + hello.Replace('\t', ' '), Until(() => raw.Dropped)); }
        Check("none of them was seated", r.Count == 1 && !a.Saw(e => e.Kind == NetKind.Joined));

        using (var raw = new Raw(port, "H\t1\t0\t0\tBad"))
        {
            foreach (var bad in new[] {
                "S\tNaN\t1\t1\t1\t1\t1\t1\t0\t0\t0\t1\t1", "S\t1\tInfinity\t1\t1\t1\t1\t1\t0\t0\t0\t1\t1", "S\t1\t1\t-∞\t1\t1\t1\t1\t0\t0\t0\t1\t1",
                "S\t1\t1\t1e999\t1\t1\t1\t1\t0\t0\t0\t1\t1", "S\t1\t1\t1\t1\t1\t1\t1\t3\t0\t0\t1\t1", "S\t1\t1\t1\t1\t1\t1\t1\t0\t256\t0\t1\t1",
                "S\t1\t1\t1\t1\t1\t1\t1\t0\t0\t0\t1", "S\t1\t1\t1\t1\t1\t1\t1\t0\t0\t0\t1\t1\t1", "S\t1,5\t1\t1\t1\t1\t1\t1\t0\t0\t0\t1\t1",
                "D\t0\tNaN\t1", "D\t-1\t5\t1", "D\t0\t5", "P\t9\t1\t1\t1\t1\t1\t1\t1\t1", "S", "?" }) raw.Say(bad);
            raw.Say("S\t1e30\t1\t1\t1\t1\t1\t1\t0\t0\t0\t9\t1"); // merely out of range: clamped
            Check("huge values are clamped", Until(() => a.Saw(e => e.Kind == NetKind.State && e.State.X == 800 && e.State.Hp == 1)));
            Check("malformed lines are ignored", a.Tally(e => e.Kind == NetKind.State) == 1 && Enumerable.Range(0, 3).All(g => a.Giant(g).Hp == 1));
            for (int i = 0; i < 20; i++) raw.Say("nonsense");
            Check("persistent nonsense is hung up on", Until(() => raw.Dropped) && Until(() => a.Saw(e => e.Kind == NetKind.Left && e.Id == 2)));
        }
        using (var raw = new Raw(port, "H\t1\t0\t0\tLong"))
        {
            raw.Bytes(Encoding.ASCII.GetBytes("C\t" + new string('y', 3000)));
            Check("oversize line is hung up on", Until(() => raw.Dropped) && !a.Saw(e => e.Kind == NetKind.Chat));
        }
        using (var raw = new Raw(port, "H\t1\t0\t0\tSplit"))
        {
            foreach (byte b in Encoding.UTF8.GetBytes("C\tslow é\nC\tnext\n")) { raw.Bytes(new[] { b }); Thread.Sleep(2); }
            Check("lines split across packets are rejoined", Until(() => a.Saw(e => e.Text == "slow é") && a.Saw(e => e.Text == "next")));
        }
        a.Net.HitGiant(0, 100, 1);
        Check("relay is still serving", a.Net.Connected && Until(() => a.Giant(0).Hp < 1));
    });

    static void Hogs() => With((r, port) =>
    {
        using var a = new Player(port, "A");
        using var b = new Player(port, "B");
        using var c = new Player(port, "C");
        using var mute = new Raw(port, "H\t1\t0\t0\tMute");     // joins, then never says another word
        using var deaf = new Raw(port, "H\t1\t0\t0\tDeaf");     // keeps talking, but never reads
        using var mumbler = new Raw(port);                      // never introduces itself
        var w = Stopwatch.StartNew();
        double worst = 0, sent = 0, mumblerGone = 0, muteGone = 0;
        var s = new WardenState { Hp = 1 };
        int seen = 0;
        while (w.Elapsed.TotalSeconds < 11.5)
        {
            // Every state is a "new action", so none are thinned; the relay's own limit applies.
            s.Seq++; s.X = s.Seq; sent = w.Elapsed.TotalSeconds; a.Net.Send(s); b.Net.Send(s); c.Net.Send(s);
            for (int i = 0; i < 20; i++) deaf.Say("B\t1");
            int now = 0;
            Until(() => (now = b.Tally(e => e.Kind == NetKind.State && e.Id == 1)) > seen, 0.5);
            worst = Math.Max(worst, w.Elapsed.TotalSeconds - sent);
            seen = now;
            Thread.Sleep(35);
            if (mumblerGone == 0 && mumbler.Dropped) mumblerGone = w.Elapsed.TotalSeconds;
            if (muteGone == 0 && b.Saw(e => e.Kind == NetKind.Left && e.Id == 4)) muteGone = w.Elapsed.TotalSeconds;
        }
        Check($"others are never held up by a client that stops reading (worst hop {worst * 1000:0} ms)", worst < 0.25);
        Check($"a caller who never introduces itself is dropped ({mumblerGone:0.0} s)", mumblerGone > 4 && mumblerGone < 6.5);
        Check($"a silent warden is dropped after ten seconds ({muteGone:0.0} s)", muteGone > 9 && muteGone < 11.5);
        Check("idle but healthy clients are kept by the heartbeat", a.Net.Connected && c.Net.Connected);
    });

    static void Stalls() => With((r, port) =>
    {
        // Thirty busy wardens make enough traffic to really fill the pipes of two that do not keep up.
        var all = new List<Player>();
        for (int k = 0; k < 30; k++) all.Add(new Player(port, "W" + k));
        using var dozy = new Raw(port, "H\t1\t0\t0\tDozy", 4096); // reads once every eight seconds
        using var deaf = new Raw(port, "H\t1\t0\t0\tDeaf", 4096); // never reads
        var s = new WardenState { Hp = 1 };
        var w = Stopwatch.StartNew();
        double deafGone = 0, nap = 8, worst = 0;
        int sent = 0;
        while (w.Elapsed.TotalSeconds < 40 && deafGone == 0)
        {
            s.Seq++; sent++;
            foreach (var p in all) { s.X = sent; p.Net.Send(s); }
            if (sent % 30 == 0) { dozy.Say("B\t1"); deaf.Say("B\t1"); }
            double at = w.Elapsed.TotalSeconds;
            Until(() => all[1].Saw(e => e.Kind == NetKind.State && e.Id == 1 && e.State.X == sent), 0.5);
            worst = Math.Max(worst, w.Elapsed.TotalSeconds - at);
            all[1].Log.RemoveAll(e => e.Kind == NetKind.State);
            Thread.Sleep(34);
            if (at > nap) { nap += 8; dozy.Read(); }
            if (r.Count < 32) deafGone = at;
        }
        Check($"a warden who never reads is dropped ({deafGone:0.0} s)", deafGone > 9 && Until(() => all[1].Saw(e => e.Kind == NetKind.Left && e.Id == 32)));
        Check($"nobody else felt it (worst hop {worst * 1000:0} ms)", worst < 0.25 && all.All(p => p.Net.Connected));
        int before = dozy.Read().Length;
        Check("one who catches up in time keeps their seat", Until(() => dozy.Read().Length > before) && r.Count == 31);
        var lines = dozy.Read().Split('\n');
        int heard = lines.Count(l => l.StartsWith("S\t")), due = sent * 30;
        Check($"their stream skipped states ({heard} of {due}) but is uncorrupted", heard < due * 0.95 && lines.Take(lines.Length - 1).All(Whole));
        foreach (var p in all) p.Dispose();
    });

    static bool Whole(string l)
    {
        int n = l.Split('\t').Length;
        return l.Length > 1 && l[1] == '\t' && (l[0] switch { 'W' => n == 3, 'J' => n == 5, 'G' => n == 5, 'A' => n == 2, 'L' => n == 2, 'S' => n == 14, 'T' => n == 3, _ => false });
    }

    static void Crowd() => With((r, port) =>
    {
        // Directly on Wire: a reader that stalls under a flood gets whole lines, then the writer is told to give up.
        var l = new Socket(AddressFamily.InterNetwork, SocketType.Stream, ProtocolType.Tcp);
        l.Bind(new IPEndPoint(IPAddress.Loopback, 0)); l.Listen(1);
        var far = new Socket(AddressFamily.InterNetwork, SocketType.Stream, ProtocolType.Tcp) { ReceiveBufferSize = 8192 };
        far.Connect(l.LocalEndPoint);
        var near = new Wire(l.Accept());
        l.Close();
        int made = 0, i = 0;
        while (made < 3000000 && near.Queue("L" + (i++) + new string('.', i % 300), false)) { made += i % 300; near.Flush(); }
        Check($"a queue that cannot drain reports failure ({made / 1024} KB in)", made < 3000000);
        var reader = new Wire(far);
        int expect = 0; bool whole = true;
        var w = Stopwatch.StartNew();
        while (expect < i - 1 && w.Elapsed.TotalSeconds < 5)
        {
            near.Flush(); reader.Fill();
            while (reader.NextLine(out var line)) { whole &= line == "L" + expect + new string('.', (expect + 1) % 300); expect++; }
        }
        Check($"nothing lost or repeated through partial sends ({expect} lines)", whole && expect == i - 1);
        near.Close(); reader.Close();

        var all = new List<Player>();
        for (int k = 0; k < 32; k++) all.Add(new Player(port, "W" + k));
        Check("thirty-two wardens fit", r.Count == 32);
        using var extra = new Player(port, "Extra", wait: false);
        Check("the next is told it is full", Until(() => extra.Status == "This march is full." && !extra.Net.Connected));
        var s = new WardenState { Hp = 1 };
        for (int k = 0; k < 30; k++) { s.X = k; foreach (var p in all) p.Net.Send(s); Thread.Sleep(34); }
        Check("everyone hears everyone", Until(() => all.All(p => p.Log.Concat(Pulled(p)).Where(e => e.Kind == NetKind.State).Select(e => e.Id).Distinct().Count() == 31)));
        foreach (var p in all) p.Dispose();
        Check("all leave", Until(() => r.Count == 0));
        using var again = new Player(port, "Again");
        Check("an emptied march takes new wardens", again.Net.Lead);
    });

    static List<NetEvent> Pulled(Player p) { p.Pull(); return p.Log; }

    static void Unreachable()
    {
        int port = FreePort();
        using var a = new Player(port, "A", wait: false);
        var w = Stopwatch.StartNew();
        Check("closed port reports: " + (Until(() => a.Status != null) ? a.Status : "nothing"), a.Status != null && !a.Net.Connected);
        a.Net.Send(default); a.Net.Chat("hi"); a.Net.HitGiant(0, 1, 1); a.Net.Pose(default);
        using var b = new Player(port, "B", host: "no-such-host.invalid", wait: false);
        Check("unknown host reports: " + (Until(() => b.Status != null, 15) ? b.Status : "nothing"), b.Status != null && !b.Net.Connected);
        using var c = new Player(0, "C", wait: false);
        Check("bad port reports: " + (Until(() => c.Status != null) ? c.Status : "nothing"), c.Status != null);
        using var d = new Player(port, "D", host: null, wait: false);
        Check("no host reports: " + (Until(() => d.Status != null) ? d.Status : "nothing"), d.Status != null);

        // Accepts, but never answers.
        var l = new TcpListener(IPAddress.Loopback, 0);
        l.Start();
        using var e = new Player(((IPEndPoint)l.LocalEndpoint).Port, "E", wait: false);
        Check("a stranger's server reports: " + (Until(() => e.Status != null, 8) ? e.Status : "nothing"), e.Status != null && !e.Net.Connected);
        l.Stop();

        w.Restart();
        using var f = new Player(7777, "F", host: "10.255.255.1", wait: false);
        Check("Connect does not block", w.ElapsedMilliseconds < 100);
        w.Restart();
        f.Net.Close();
        Check("Close during a connect does not block", w.ElapsedMilliseconds < 100);
    }

    static void Stopping()
    {
        int port = FreePort();
        for (int i = 0; i < 5; i++)
        {
            var r = new Relay(port);
            r.Start();
            if (i == 0)
            {
                bool threw = false;
                var second = new Relay(port);
                try { second.Start(); } catch (SocketException) { threw = true; }
                second.Stop();
                Check("a taken port is reported by Start", threw);
            }
            using var a = new Player(port, "A");
            r.Stop(); r.Stop();
            Check($"Stop #{i + 1}: client hears of it", Until(() => !a.Net.Connected && a.Status == "The connection to the march was lost."));
        }
        var s = new Socket(AddressFamily.InterNetwork, SocketType.Stream, ProtocolType.Tcp);
        bool free = true;
        try { s.Bind(new IPEndPoint(IPAddress.Any, port)); s.Listen(1); } catch (SocketException) { free = false; }
        s.Close();
        Check("Stop frees the port", free);
        var again = new Relay(port);
        again.Start(); again.Stop(); again.Start();
        using (new Player(port, "B")) Check("a relay can be restarted", again.Count == 1);
        again.Stop();
        Check("Count is zero after Stop", again.Count == 0);
    }
}
