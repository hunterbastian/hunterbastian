// Wealdfall relay: the small authoritative server every march runs on. Pure C# (no UnityEngine) so the
// same file is used in-game (someone hosts) and by the dedicated server in /Server.
//
// Wire format: TCP, one message per '\n' line, UTF-8, tab-separated fields, invariant numbers.
//   client -> relay                              relay -> client
//   H version walker hue name   hello            W id clock              welcome
//   S <state>                   my state         J id walker hue name    someone is here
//   P <pose>                    giant pose       L id                    someone left
//   D giant damage life         hit a giant      S id <state> / P <pose>
//   R walker                    refitted         J again, same id       ...with a new walker
//   C text                      chat             C id text
//   B time                      heartbeat        T time clock            heartbeat reply (clock sync)
//                                                G giant hp life slain   shared giant health
//                                                A id                    who simulates the giants
//                                                X text                  refused, with the reason
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Globalization;
using System.Net;
using System.Net.Sockets;
using System.Text;
using System.Threading;

namespace Wealdfall
{
    public struct WardenState
    {
        public int Id;
        public float X, Y, Z, Yaw, WX, WZ, WYaw;
        public byte Mode;   // 0 on foot, 1 piloting, 2 fallen
        public byte Act;    // animation/action code
        public byte Seq;    // increments when a new action starts
        public float Hp;    // 0..1
        public int Level;
    }

    public sealed class WardenInfo
    {
        public int Id;
        public string Name;
        public int Walker;  // walker and its weapons, packed: 0..Relay.MaxFit
        public int Hue;     // 0..5
    }

    public struct GiantPose
    {
        public int Giant;   // 0..2
        public float X, Z, Yaw;
        public byte Phase, Move, Seq;
        public float TX, TZ; // aim point of the current move
    }

    public sealed class Relay
    {
        public static readonly float[] GiantMax = { 6800, 14000, 4800 };
        public const int MaxFit = 1679615;      // walker and seven weapons, base 6; see Fit.Pack
        public const float GiantReturn = 240; // seconds until a slain giant wakes again

        const int MaxPlayers = 32, MaxWaiting = 8;   // joined / connected but not yet introduced
        const double IdleLimit = 10, HelloLimit = 5; // seconds
        const int MaxStrikes = 20;                   // malformed lines before we hang up
        const float MaxHit = 600;

        internal double ReturnAfter = GiantReturn;   // tests shorten this

        sealed class Peer
        {
            public Wire Wire;
            public WardenInfo Who;                   // null until the hello
            public bool Dead;
            public int Strikes;
            public double Since, Heard;
            public Bucket State = new Bucket(30, 15), Pose = new Bucket(40, 20), Hit = new Bucket(20, 20),
                          Chat = new Bucket(1, 4), Fit = new Bucket(1, 5), Beat = new Bucket(5, 10);
        }

        sealed class Giant
        {
            public double Hp = 1;                    // stored as a fraction, so rescaling the max preserves it
            public int Life = 1;
            public bool Slain, Dirty;
            public double WakesAt;
        }

        readonly int _port;
        readonly List<Peer> _peers = new List<Peer>();
        readonly Giant[] _giants = new Giant[GiantMax.Length];
        Socket _listener;
        Thread _thread;
        volatile bool _running;
        volatile int _count;
        int _nextId, _lead;
        double _born;

        public Relay(int port) { _port = port; }

        /// Wardens currently joined.
        public int Count { get { return _count; } }

        /// Opens the port on every IPv4 interface. Throws SocketException if the port is already taken.
        public void Start()
        {
            if (_running) return;
            Stop(); // tidy up if an earlier run died on its own
            var s = new Socket(AddressFamily.InterNetwork, SocketType.Stream, ProtocolType.Tcp);
            try { s.Bind(new IPEndPoint(IPAddress.Any, _port)); s.Listen(16); s.Blocking = false; }
            catch { s.Close(); throw; }
            _listener = s;
            for (int i = 0; i < _giants.Length; i++) _giants[i] = new Giant();
            _nextId = _lead = 0;
            _born = Wire.Now;
            _running = true;
            _thread = new Thread(Run) { IsBackground = true, Name = "Wealdfall relay" };
            _thread.Start();
        }

        /// Hangs up on everyone and frees the port before returning. Safe to call twice.
        public void Stop()
        {
            _running = false;
            var t = _thread;
            if (t != null && t != Thread.CurrentThread) t.Join(3000);
            _thread = null;
        }

        double Clock { get { return Wire.Now - _born; } }

        // One thread owns everything and every socket is non-blocking, so there are no locks here and no
        // client can stall another.
        void Run()
        {
            var ready = new List<Socket>();
            while (_running)
            {
                try
                {
                    bool backlog = false;
                    ready.Clear();
                    ready.Add(_listener);
                    foreach (var p in _peers) { ready.Add(p.Wire.Socket); backlog |= p.Wire.Pending; }
                    Socket.Select(ready, null, null, backlog ? 10000 : 50000);

                    if (ready.Contains(_listener)) Accept();
                    foreach (var p in _peers) Pump(p);
                    WakeGiants();
                    Sweep();
                    foreach (var p in _peers) if (!p.Wire.Flush()) p.Dead = true;
                    Thread.Sleep(1); // lets a burst gather into one packet and caps the loop rate
                }
                catch (Exception) { Thread.Sleep(10); } // nothing a peer does may end the march
            }
            foreach (var p in _peers) p.Wire.Close();
            _peers.Clear();
            _count = 0;
            try { _listener.Close(); } catch (Exception) { }
        }

        void Accept()
        {
            for (int i = 0; i < 16 && _listener.Poll(0, SelectMode.SelectRead); i++)
            {
                Socket s = null;
                try
                {
                    s = _listener.Accept();
                    if (_peers.Count - _count >= MaxWaiting) { s.Close(); continue; }
                    _peers.Add(new Peer { Wire = new Wire(s), Since = Wire.Now, Heard = Wire.Now });
                }
                catch (Exception) { if (s != null) s.Close(); } // they hung up while we were answering
            }
        }

        void Pump(Peer p)
        {
            try
            {
                if (!p.Wire.Fill()) p.Dead = true;
                while (!p.Dead && p.Wire.NextLine(out string line))
                {
                    p.Heard = Wire.Now;
                    if (!Handle(p, line) && (p.Who == null || ++p.Strikes >= MaxStrikes)) p.Dead = true;
                }
                if (p.Wire.Oversize || p.Wire.Stuck || Wire.Now - p.Heard > IdleLimit) p.Dead = true;
                if (p.Who == null && Wire.Now - p.Since > HelloLimit) p.Dead = true;
            }
            catch (Exception) { p.Dead = true; }
        }

        /// False when the line is malformed. Well-formed lines we choose to ignore still return true.
        bool Handle(Peer p, string line)
        {
            var f = new Fields(line);
            char kind = f.Kind();
            if (p.Who == null) return kind == 'H' && Hello(p, ref f);
            switch (kind)
            {
                case 'S':
                    var s = f.State();
                    if (!f.Done) return false;
                    if (p.State.Take()) Broadcast("S\t" + p.Who.Id + "\t" + Wire.Text(s), p, true);
                    return true;
                case 'P':
                    var pose = f.Pose();
                    if (!f.Done) return false;
                    if (p.Who.Id == _lead && p.Pose.Take()) Broadcast("P\t" + Wire.Text(pose), p, true);
                    return true;
                case 'D':
                    int g = f.Int(0, GiantMax.Length - 1);
                    float damage = f.Num(0, MaxHit);
                    int life = f.Int(0, int.MaxValue);
                    if (!f.Done) return false;
                    if (p.Hit.Take()) Strike(_giants[g], g, damage, life);
                    return true;
                case 'R':
                    int fit = f.Int(0, MaxFit);
                    if (!f.Done) return false;
                    if (p.Fit.Take()) { p.Who.Walker = fit; Broadcast(Card(p.Who), p, false); }
                    return true;
                case 'C':
                    string text = Wire.CleanChat(f.Rest());
                    if (text.Length > 0 && p.Chat.Take()) Broadcast("C\t" + p.Who.Id + "\t" + text, null, false);
                    return true;
                case 'B':
                    double sent = f.Real();
                    if (!f.Done) return false;
                    if (p.Beat.Take()) Tell(p, "T\t" + Wire.Num(sent) + "\t" + Wire.Num(Clock));
                    return true;
                default: return false;
            }
        }

        bool Hello(Peer p, ref Fields f)
        {
            int version = f.Int(0, int.MaxValue);
            if (!f.Bad && version != Wire.Version) return Refuse(p, "This march runs a different version of Wealdfall.");
            int walker = f.Int(0, MaxFit), hue = f.Int(0, 5);
            string name = Wire.CleanName(f.Rest());
            if (!f.Done) return false;
            if (_count >= MaxPlayers) return Refuse(p, "This march is full.");

            var who = new WardenInfo { Id = ++_nextId, Name = name, Walker = walker, Hue = hue };
            Tell(p, "W\t" + who.Id + "\t" + Wire.Num(Clock));
            foreach (var o in _peers) if (o.Who != null && !o.Dead) Tell(p, Card(o.Who));
            for (int i = 0; i < _giants.Length; i++) Tell(p, Health(i));
            p.Who = who;
            _count = _count + 1; // giant max health follows Count, see Strike
            Broadcast(Card(who), p, false);
            if (!Elect()) Tell(p, "A\t" + _lead);
            return true;
        }

        bool Refuse(Peer p, string why)
        {
            Tell(p, "X\t" + why);
            p.Wire.Flush();
            return false;
        }

        void Strike(Giant g, int index, float damage, int life)
        {
            if (g.Slain || life != g.Life || damage <= 0) return;
            g.Hp -= damage / (GiantMax[index] * (1 + 0.6 * (Math.Max(1, _count) - 1)));
            g.Dirty = true;
            if (g.Hp > 1e-6) return;
            g.Hp = 0;
            g.Slain = true;
            g.WakesAt = Wire.Now + ReturnAfter;
        }

        void WakeGiants()
        {
            for (int i = 0; i < _giants.Length; i++)
            {
                var g = _giants[i];
                if (g.Slain && !g.Dirty && Wire.Now >= g.WakesAt)
                {
                    g.Slain = false; g.Hp = 1; g.Life++; g.Dirty = true;
                }
                // Many blows in one tick become a single message.
                if (g.Dirty) { g.Dirty = false; Broadcast(Health(i), null, false); }
            }
        }

        /// Removes the dead. Telling the others can overflow another peer, hence the outer loop.
        void Sweep()
        {
            for (int i; (i = _peers.FindIndex(p => p.Dead)) >= 0;)
            {
                var gone = _peers[i];
                _peers.RemoveAt(i);
                gone.Wire.Close();
                if (gone.Who == null) continue;
                _count = _count - 1;
                Broadcast("L\t" + gone.Who.Id, null, false);
                Elect();
            }
        }

        /// The longest-standing warden simulates the giants. True if that changed (and everyone was told).
        bool Elect()
        {
            int lead = 0;
            foreach (var p in _peers)
                if (p.Who != null && !p.Dead && (lead == 0 || p.Who.Id < lead)) lead = p.Who.Id;
            if (lead == _lead) return false;
            _lead = lead;
            if (lead != 0) Broadcast("A\t" + lead, null, false);
            return true;
        }

        string Health(int i)
        {
            var g = _giants[i];
            double hp = g.Slain ? 0 : Math.Max(g.Hp, 0.0001); // never show an empty bar on a living giant
            return "G\t" + i + "\t" + Wire.Num(hp) + "\t" + g.Life + "\t" + (g.Slain ? 1 : 0);
        }

        static string Card(WardenInfo w) { return "J\t" + w.Id + "\t" + w.Walker + "\t" + w.Hue + "\t" + w.Name; }

        static void Tell(Peer p, string line, bool lossy = false)
        {
            if (!p.Dead && !p.Wire.Queue(line, lossy)) p.Dead = true;
        }

        void Broadcast(string line, Peer except, bool lossy)
        {
            foreach (var p in _peers) if (p != except && p.Who != null) Tell(p, line, lossy);
        }
    }

    /// Token bucket: `rate` per second on average, up to `burst` at once.
    internal struct Bucket
    {
        readonly double _rate, _burst;
        double _left, _at;
        public Bucket(double rate, double burst) { _rate = rate; _burst = _left = burst; _at = Wire.Now; }

        public bool Take()
        {
            double now = Wire.Now;
            _left = Math.Min(_burst, _left + (now - _at) * _rate);
            _at = now;
            if (_left < 1) return false;
            _left -= 1;
            return true;
        }
    }

    /// Strict reader for one line. Any missing, malformed or non-finite field sets Bad; Done also requires
    /// that nothing is left over, so callers read everything and then check Done once.
    internal struct Fields
    {
        readonly string _s;
        int _at;
        public bool Bad;
        public Fields(string s) { _s = s; _at = 0; Bad = false; }
        public bool Done { get { return !Bad && _at > _s.Length; } }

        ReadOnlySpan<char> Next()
        {
            if (_at > _s.Length) { Bad = true; return default; }
            int end = _s.IndexOf('\t', _at);
            if (end < 0) end = _s.Length;
            var part = _s.AsSpan(_at, end - _at);
            _at = end + 1;
            return part;
        }

        public char Kind() { var k = Next(); return k.Length == 1 ? k[0] : '\0'; }

        public string Rest()
        {
            if (_at > _s.Length) { Bad = true; return ""; }
            string rest = _s.Substring(_at);
            _at = _s.Length + 1;
            return rest;
        }

        public double Real()
        {
            const NumberStyles style = NumberStyles.AllowLeadingSign | NumberStyles.AllowDecimalPoint | NumberStyles.AllowExponent;
            if (double.TryParse(Next(), style, CultureInfo.InvariantCulture, out double v) && !double.IsNaN(v) && !double.IsInfinity(v)) return v;
            Bad = true;
            return 0;
        }

        /// Finite number, clamped into range.
        public float Num(double min, double max) { return (float)Math.Max(min, Math.Min(max, Real())); }

        /// Whole number; out of range counts as malformed.
        public int Int(int min, int max)
        {
            if (int.TryParse(Next(), NumberStyles.AllowLeadingSign, CultureInfo.InvariantCulture, out int v) && v >= min && v <= max) return v;
            Bad = true;
            return min;
        }

        float Pos() { return Num(-800, 800); }
        float Turn() { return Num(-1e5, 1e5); } // generous: works for degrees or radians
        byte Code() { return (byte)Int(0, 255); }

        public WardenState State()
        {
            return new WardenState // initialisers run in order, which is the wire order
            {
                X = Pos(), Y = Pos(), Z = Pos(), Yaw = Turn(), WX = Pos(), WZ = Pos(), WYaw = Turn(),
                Mode = (byte)Int(0, 2), Act = Code(), Seq = Code(), Hp = Num(0, 1), Level = Int(0, 9999)
            };
        }

        public GiantPose Pose()
        {
            return new GiantPose
            {
                Giant = Int(0, Relay.GiantMax.Length - 1), X = Pos(), Z = Pos(), Yaw = Turn(),
                Phase = Code(), Move = Code(), Seq = Code(), TX = Pos(), TZ = Pos()
            };
        }
    }

    /// One non-blocking TCP connection that speaks lines, with bounded buffers both ways. Shared by both ends.
    /// Reading belongs to one thread; Queue, Flush and Close may be called from any.
    internal sealed class Wire
    {
        public const int Version = 1, MaxLine = 1024, NameMax = 18, ChatMax = 160;
        const int OutMax = 64 * 1024, LossyMax = OutMax / 2; // past half full, only messages that matter get in

        static readonly Stopwatch Watch = Stopwatch.StartNew();
        /// Monotonic seconds, unaffected by changes to the system clock.
        public static double Now { get { return Watch.Elapsed.TotalSeconds; } }

        public readonly Socket Socket;
        readonly byte[] _in = new byte[8 * 1024], _out = new byte[OutMax];
        int _inStart, _inEnd, _outLen;
        bool _broken;
        double _moved = Now;

        /// The peer sent a line longer than MaxLine; hang up.
        public bool Oversize { get; private set; }
        public bool Pending { get { lock (_out) return _outLen > 0; } }
        /// Nothing we queued has moved for ten seconds: the peer has stopped reading.
        public bool Stuck { get { lock (_out) return _outLen > 0 && Now - _moved > 10; } }

        public Wire(Socket s)
        {
            Socket = s;
            s.Blocking = false;
            s.NoDelay = true;
            s.SendBufferSize = 64 * 1024; // keep the backlog where we can see and drop it, not in the kernel
        }

        /// Reads whatever has arrived. False once the connection has ended.
        public bool Fill()
        {
            if (_inEnd == _in.Length) return true; // unread lines waiting
            int n = Socket.Receive(_in, _inEnd, _in.Length - _inEnd, SocketFlags.None, out SocketError err);
            if (err == SocketError.WouldBlock || err == SocketError.Interrupted) return true;
            if (err != SocketError.Success || n <= 0) return false;
            _inEnd += n;
            return true;
        }

        public bool NextLine(out string line)
        {
            line = null;
            int nl = Array.IndexOf(_in, (byte)'\n', _inStart, _inEnd - _inStart);
            int len = (nl < 0 ? _inEnd : nl) - _inStart;
            if (len > MaxLine) { Oversize = true; return false; }
            if (nl >= 0)
            {
                line = Encoding.UTF8.GetString(_in, _inStart, len);
                _inStart = nl + 1;
                return true;
            }
            Buffer.BlockCopy(_in, _inStart, _in, 0, len); // slide the partial line to the front
            _inStart = 0;
            _inEnd = len;
            return false;
        }

        /// Lossy lines are silently skipped when the peer is behind. False when it is hopelessly behind.
        public bool Queue(string line, bool lossy)
        {
            int size = Encoding.UTF8.GetByteCount(line) + 1;
            lock (_out)
            {
                if (_broken) return false;
                if (_outLen + size > (lossy ? LossyMax : OutMax)) return lossy;
                Encoding.UTF8.GetBytes(line, 0, line.Length, _out, _outLen);
                _outLen += size;
                _out[_outLen - 1] = (byte)'\n';
                return true;
            }
        }

        /// Sends as much as the network will take right now without waiting.
        public bool Flush()
        {
            lock (_out)
            {
                if (_broken) return false;
                int at = 0;
                try
                {
                    while (at < _outLen)
                    {
                        int n = Socket.Send(_out, at, _outLen - at, SocketFlags.None, out SocketError err); // may be partial
                        if (err == SocketError.WouldBlock || err == SocketError.Interrupted) break;
                        if (err != SocketError.Success || n <= 0) { _broken = true; return false; }
                        at += n;
                    }
                }
                catch (Exception) { _broken = true; return false; }
                if (at > 0) Buffer.BlockCopy(_out, at, _out, 0, _outLen - at);
                _outLen -= at;
                if (at > 0 || _outLen == 0) _moved = Now;
                return true;
            }
        }

        public void Close()
        {
            lock (_out)
            {
                _broken = true;
                try { Socket.Close(); } catch (Exception) { }
            }
        }

        public static string Num(double v) { return v.ToString("0.####", CultureInfo.InvariantCulture); }

        public static string Text(in WardenState s)
        {
            return string.Join("\t", Num(s.X), Num(s.Y), Num(s.Z), Num(s.Yaw), Num(s.WX), Num(s.WZ), Num(s.WYaw),
                Num(s.Mode), Num(s.Act), Num(s.Seq), Num(s.Hp), Num(s.Level));
        }

        public static string Text(in GiantPose p)
        {
            return string.Join("\t", Num(p.Giant), Num(p.X), Num(p.Z), Num(p.Yaw),
                Num(p.Phase), Num(p.Move), Num(p.Seq), Num(p.TX), Num(p.TZ));
        }

        /// Letters, digits, single spaces, ' and - only.
        public static string CleanName(string raw)
        {
            var b = new StringBuilder();
            bool real = false;
            foreach (char c in raw ?? "")
            {
                if (b.Length == NameMax) break;
                bool word = char.IsLetterOrDigit(c);
                if (word || c == '\'' || c == '-' || (c == ' ' && b.Length > 0 && b[b.Length - 1] != ' ')) b.Append(c);
                real |= word;
            }
            return real ? b.ToString().TrimEnd() : "Warden";
        }

        /// Drops control characters, line breaks, invisible/bidi formatting and broken surrogates.
        public static string CleanChat(string raw)
        {
            var b = new StringBuilder();
            raw = raw ?? "";
            for (int i = 0; i < raw.Length && b.Length < ChatMax; i++)
            {
                char c = raw[i];
                if (char.IsSurrogate(c))
                {
                    if (i + 1 == raw.Length || !char.IsSurrogatePair(c, raw[i + 1])) continue;
                    if (b.Length + 2 > ChatMax) break;
                    b.Append(c).Append(raw[++i]);
                    continue;
                }
                switch (char.GetUnicodeCategory(c))
                {
                    case UnicodeCategory.Control:
                    case UnicodeCategory.Format:
                    case UnicodeCategory.LineSeparator:
                    case UnicodeCategory.ParagraphSeparator: continue;
                }
                b.Append(c);
            }
            return b.ToString().Trim();
        }
    }
}
