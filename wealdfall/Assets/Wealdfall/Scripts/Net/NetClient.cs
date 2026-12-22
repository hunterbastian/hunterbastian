// The game's side of the relay (see Relay.cs for the wire format). Pure C#, no UnityEngine.
// Everything public is called from the main thread and never blocks; one background thread per
// connection does the connecting, reading and heartbeats.
using System;
using System.Collections.Generic;
using System.Net;
using System.Net.Sockets;
using System.Threading;

namespace Wealdfall
{
    public enum NetKind { Joined, Left, State, Chat, GiantHp, GiantPose, Lead, Status }

    /// Which fields are filled in depends on Kind:
    ///   Joined    Who, Id           someone else is on the march (also sent for each warden already there)
    ///   Left      Id
    ///   State     State, Id         someone else's latest state
    ///   Chat      Id, Text          includes your own lines
    ///   GiantHp   Giant, Hp, Life, Slain   Slain repeats for anyone joining while the giant is down
    ///   GiantPose Pose, Giant       never sent to the lead
    ///   Lead      Id                who simulates the giants now; compare with MyId or read Lead
    ///   Status    Text              joined, refused, unreachable or lost; check Connected
    public sealed class NetEvent
    {
        public NetKind Kind;
        public WardenInfo Who;
        public int Id;
        public string Text;
        public WardenState State;
        public GiantPose Pose;
        public int Giant;
        public float Hp;    // 0..1
        public int Life;    // spawn generation
        public bool Slain;
    }

    public sealed class NetClient
    {
        const double ConnectLimit = 5, WelcomeLimit = 5, SilenceLimit = 10, BeatEvery = 2; // seconds
        const int QueueSoft = 4096, QueueHard = 16384; // events waiting for the main thread

        /// One attempt to join. Abandoned ones finish on their own and can no longer touch the client.
        sealed class Session
        {
            public string Host, Name;
            public int Port, Walker, Hue;
            public volatile bool Closed;
            public volatile Wire Wire;
        }

        readonly object _gate = new object();
        readonly Queue<NetEvent> _events = new Queue<NetEvent>();
        volatile Session _session;
        volatile bool _connected, _lead;
        volatile int _myId;

        double _offset, _target, _read, _bestTrip; // server clock = Wire.Now + _offset; guarded by _gate

        Bucket _stateRate;
        readonly Bucket[] _poseRate = new Bucket[3];
        readonly GiantPose[] _lastPose = new GiantPose[3];
        WardenState _lastState;

        internal static int LiveThreads; // for the leak test

        public bool Connected { get { return _connected; } }
        public int MyId { get { return _myId; } }
        /// This client simulates the giants.
        public bool Lead { get { return _lead; } }

        /// Server clock in seconds. Corrections are eased in, so it never jumps or runs backwards while connected.
        /// Offline it simply keeps running.
        public double MarchTime
        {
            get
            {
                lock (_gate)
                {
                    double now = Wire.Now, step = (now - _read) * 0.1, gap = _target - _offset;
                    _read = now;
                    _offset = Math.Abs(gap) > 1 ? _target : _offset + Math.Max(-step, Math.Min(step, gap));
                    return now + _offset;
                }
            }
        }

        /// Returns at once. A Status event follows with the outcome. Replaces any current connection.
        public void Connect(string host, int port, string name, int walker, int hue)
        {
            Close();
            var s = new Session
            {
                Host = (host ?? "").Trim(), Port = port, Name = Wire.CleanName(name),
                Walker = Math.Max(0, Math.Min(Relay.MaxFit, walker)), Hue = Math.Max(0, Math.Min(5, hue))
            };
            _stateRate = new Bucket(29, 2); // a touch under the relay's limits
            for (int i = 0; i < 3; i++) _poseRate[i] = new Bucket(13, 2);
            _session = s;
            new Thread(() => Run(s)) { IsBackground = true, Name = "Wealdfall client" }.Start();
        }

        /// Leaves quietly: no Status event, and anything unread is discarded. Safe to call at any time.
        public void Close()
        {
            Session s;
            lock (_gate)
            {
                s = _session;
                _session = null;
                _events.Clear();
                _connected = _lead = false;
                _myId = 0;
            }
            if (s == null) return;
            s.Closed = true;
            var w = s.Wire;
            if (w == null) return;
            w.Flush();
            try { w.Socket.Shutdown(SocketShutdown.Both); } catch (Exception) { } // wakes the thread, which cleans up
        }

        public bool TryNext(out NetEvent e)
        {
            lock (_gate)
            {
                e = _events.Count > 0 ? _events.Dequeue() : null;
                return e != null;
            }
        }

        /// Call as often as you like, even every frame: it thins itself to 29 a second, and lets a new action through at once.
        public void Send(in WardenState s)
        {
            if (!_connected || !Finite(s.X + s.Y + s.Z + s.Yaw + s.WX + s.WZ + s.WYaw + s.Hp)) return;
            bool fresh = s.Seq != _lastState.Seq || s.Act != _lastState.Act || s.Mode != _lastState.Mode;
            if (!_stateRate.Take() && !fresh) return;
            _lastState = s;
            Post("S\t" + Wire.Text(s), true);
        }

        /// Tells the march your walker or its weapons changed. Others get Joined again with the same Id.
        public void Refit(int walker) { if (walker >= 0 && walker <= Relay.MaxFit) Post("R\t" + walker, false); }

        /// The relay allows one a second with a small burst; the rest are ignored.
        public void Chat(string text)
        {
            text = Wire.CleanChat(text);
            if (text.Length > 0) Post("C\t" + text, false);
        }

        /// One call per blow: the relay takes at most 20 a second, 600 damage each. `life` is the Life from the latest
        /// GiantHp event, so a blow that lands after the giant fell cannot hurt its next self.
        public void HitGiant(int giant, float damage, int life)
        {
            if (giant < 0 || giant > 2 || !Finite(damage) || damage <= 0) return;
            Post("D\t" + giant + "\t" + Wire.Num(damage) + "\t" + life, false);
        }

        /// Lead only, otherwise ignored. Thinned to 13 a second per giant; a new phase or move goes at once.
        public void Pose(in GiantPose p)
        {
            int g = p.Giant;
            if (!_lead || g < 0 || g > 2 || !Finite(p.X + p.Z + p.Yaw + p.TX + p.TZ)) return;
            bool fresh = p.Seq != _lastPose[g].Seq || p.Move != _lastPose[g].Move || p.Phase != _lastPose[g].Phase;
            if (!_poseRate[g].Take() && !fresh) return;
            _lastPose[g] = p;
            Post("P\t" + Wire.Text(p), true);
        }

        static bool Finite(float v) { return !float.IsNaN(v) && !float.IsInfinity(v); }

        /// Queues a line and hands it straight to the network if there is room; never waits.
        void Post(string line, bool lossy)
        {
            var s = _session;
            var w = s == null ? null : s.Wire;
            if (w == null || !_connected) return;
            if (w.Queue(line, lossy)) w.Flush(); // failures surface on the background thread
        }

        // ---- background thread ----

        void Run(Session s)
        {
            Interlocked.Increment(ref LiveThreads);
            string end;
            try { end = Dial(s) ?? Listen(s); }
            catch (Exception) { end = "The connection to the march was lost."; }
            var w = s.Wire;
            if (w != null) w.Close();
            lock (_gate)
            {
                if (_session == s) // otherwise Close or a newer Connect already took over
                {
                    _session = null;
                    _connected = _lead = false;
                    _myId = 0;
                    _events.Enqueue(new NetEvent { Kind = NetKind.Status, Text = end });
                }
            }
            Interlocked.Decrement(ref LiveThreads);
        }

        /// Null on success, otherwise what went wrong in plain English.
        static string Dial(Session s)
        {
            string where = s.Host + ":" + s.Port;
            if (s.Host.Length == 0) return "Enter the address of a march to join.";
            if (s.Port < 1 || s.Port > 65535) return "The port must be between 1 and 65535.";

            IPAddress[] found;
            if (IPAddress.TryParse(s.Host, out IPAddress ip)) found = new[] { ip };
            else
            {
                try { found = Dns.GetHostAddresses(s.Host); }
                catch (Exception) { found = new IPAddress[0]; }
                if (found.Length == 0) return "Could not find \"" + s.Host + "\". Check the address and your connection.";
            }
            // The relay listens on IPv4, so try those first; IPv6 still matters on NAT64 mobile networks.
            Array.Sort(found, (a, b) => Rank(a).CompareTo(Rank(b)));

            bool refused = false;
            foreach (var address in found)
            {
                if (s.Closed) return "";
                Socket sock = null;
                try
                {
                    sock = new Socket(address.AddressFamily, SocketType.Stream, ProtocolType.Tcp);
                    var attempt = sock.BeginConnect(new IPEndPoint(address, s.Port), null, null);
                    double until = Wire.Now + ConnectLimit;
                    while (!attempt.AsyncWaitHandle.WaitOne(50) && !s.Closed && Wire.Now < until) { }
                    if (!attempt.IsCompleted) { sock.Close(); continue; }
                    sock.EndConnect(attempt);
                    s.Wire = new Wire(sock);
                    return null;
                }
                catch (Exception e)
                {
                    if (sock != null) sock.Close();
                    refused |= e is SocketException se && se.SocketErrorCode == SocketError.ConnectionRefused;
                }
            }
            return refused
                ? "No march is running at " + where + ". Check the address, and that the host has started."
                : "Could not reach " + where + ". Check the address, and that you are on the same network.";
        }

        static int Rank(IPAddress a) { return a.AddressFamily == AddressFamily.InterNetwork ? 0 : 1; }

        /// Runs until the connection ends; returns the reason.
        string Listen(Session s)
        {
            var w = s.Wire;
            w.Queue("H\t" + Wire.Version + "\t" + s.Walker + "\t" + s.Hue + "\t" + s.Name, false);
            double began = Wire.Now, heard = began, nextBeat = began;
            int beats = 0;
            while (!s.Closed)
            {
                if (!w.Flush() || w.Stuck) break;
                bool readable = w.Socket.Poll(w.Pending ? 5000 : 50000, SelectMode.SelectRead);
                double now = Wire.Now;
                if (readable)
                {
                    if (!w.Fill()) break;
                    while (w.NextLine(out string line))
                    {
                        heard = now;
                        if (line.StartsWith("X\t", StringComparison.Ordinal)) return Wire.CleanChat(line.Substring(2));
                        if (!Handle(s, line)) return "Fell too far behind the march and lost it.";
                    }
                    if (w.Oversize) break;
                }
                if (!_connected && now - began > WelcomeLimit) return "Something answered at " + s.Host + ":" + s.Port + ", but it is not a Wealdfall march.";
                if (now - heard > SilenceLimit) break;
                if (_connected && now >= nextBeat)
                {
                    w.Queue("B\t" + Wire.Num(now), false);
                    nextBeat = now + (++beats < 5 ? 0.25 : BeatEvery); // a few quick ones first to settle the clock
                }
            }
            return _connected ? "The connection to the march was lost." : "The march closed the door before you could join.";
        }

        /// Malformed or unknown lines are skipped. False only if the main thread has stopped reading events.
        bool Handle(Session s, string line)
        {
            var f = new Fields(line);
            var e = new NetEvent();
            bool lossy = false;
            char kind = f.Kind();
            double a = 0, b = 0;
            switch (kind)
            {
                case 'W':
                    e.Kind = NetKind.Status; e.Id = f.Int(1, int.MaxValue); b = f.Real();
                    e.Text = "You have joined the march.";
                    break;
                case 'T': a = f.Real(); b = f.Real(); break;
                case 'J':
                    e.Kind = NetKind.Joined; e.Id = f.Int(1, int.MaxValue);
                    e.Who = new WardenInfo { Id = e.Id, Walker = f.Int(0, Relay.MaxFit), Hue = f.Int(0, 5), Name = Wire.CleanName(f.Rest()) };
                    break;
                case 'L': e.Kind = NetKind.Left; e.Id = f.Int(1, int.MaxValue); break;
                case 'S':
                    e.Kind = NetKind.State; e.Id = f.Int(1, int.MaxValue);
                    e.State = f.State(); e.State.Id = e.Id;
                    lossy = true;
                    break;
                case 'P': e.Kind = NetKind.GiantPose; e.Pose = f.Pose(); e.Giant = e.Pose.Giant; lossy = true; break;
                case 'C': e.Kind = NetKind.Chat; e.Id = f.Int(1, int.MaxValue); e.Text = Wire.CleanChat(f.Rest()); break;
                case 'G':
                    e.Kind = NetKind.GiantHp; e.Giant = f.Int(0, 2); e.Hp = f.Num(0, 1);
                    e.Life = f.Int(0, int.MaxValue); e.Slain = f.Int(0, 1) == 1;
                    break;
                case 'A': e.Kind = NetKind.Lead; e.Id = f.Int(1, int.MaxValue); break;
                default: return true;
            }
            if (!f.Done) return true;

            lock (_gate)
            {
                if (_session != s) return true;
                double now = Wire.Now;
                if (kind == 'T')
                {
                    // Trust only quick round trips; a delayed one says little about when the clock was read.
                    double trip = now - a;
                    if (trip < 0 || trip > _bestTrip * 1.5 + 0.005) { _bestTrip = _bestTrip * 1.2 + 0.001; return true; }
                    _bestTrip = Math.Min(_bestTrip, trip);
                    _target = b + trip / 2 - now;
                    return true;
                }
                if (kind == 'W')
                {
                    _myId = e.Id;
                    _offset = _target = b - now;
                    _read = now;
                    _bestTrip = 1;
                    _connected = true;
                }
                if (kind == 'A') _lead = e.Id == _myId;
                if (_events.Count >= QueueHard) return false;
                if (!lossy || _events.Count < QueueSoft) _events.Enqueue(e);
                return true;
            }
        }
    }
}
