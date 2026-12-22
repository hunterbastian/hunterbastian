using System;
using System.Collections.Concurrent;
using System.Collections.Generic;
using System.Threading.Tasks;
using UnityEngine;

namespace Wealdfall
{
    /// <summary>
    /// Everything audible. Recorded clips in Resources/Audio win (id, or takes id_1, id_2, …); anything missing is
    /// synthesised off the main thread and arrives over the first seconds. Asking for a sound that is not ready is
    /// harmless: one-shots are skipped, music and wind start as soon as they can.
    /// Call Init once, Tick every frame. All calls belong on the main thread.
    /// </summary>
    public static class Sound
    {
        public static float Master = 1f, MusicLevel = .55f, VoiceLevel = 1f;

        /// <summary>True while a spoken line is playing.</summary>
        public static bool Speaking { get { return voice != null && voice.isPlaying; } }

        enum Reach { Near, Mid, Far }                       // a warden, a walker, a giant

        sealed class Entry
        {
            public Reach Reach;
            public float Gain, Gap, Wander;                 // level, least seconds between plays, pitch variation
            public int Takes;                               // how many synthetic takes to make
            public float Last = -99f;
            public int Previous = -1;
            public bool Synthetic;                          // made here, so it loops without a seam
            public readonly List<AudioClip> Clips = new List<AudioClip>();
        }

        struct Pcm { public int Epoch; public string Id; public float[] Samples; }

        const int Voices = 20, MaxTakes = 8, ClipsPerFrame = 2;
        const float CrossFade = 2.5f, Overlap = 3f;         // seconds: between tracks, and between a recorded track and itself
        static readonly float[] Range = { 40f, 120f, 300f }, FullWithin = { 2.5f, 8f, 22f };

        static readonly Dictionary<string, Entry> Book = new Dictionary<string, Entry>();
        static readonly Queue<string> toProbe = new Queue<string>();
        static readonly HashSet<string> silentLines = new HashSet<string>();
        static readonly ConcurrentQueue<string> toMake = new ConcurrentQueue<string>();
        static readonly ConcurrentQueue<Pcm> made = new ConcurrentQueue<Pcm>();

        static GameObject root;
        static AudioSource[] pool;
        static float[] started;
        static Reach[] tuned;                               // which reach each source is currently set up for
        static AnimationCurve[] falloff;
        static AudioSource flat, voice;
        static Deck music, bed;
        static float duck = 1f;
        static bool deviceChanged;
        static Transform ear;
        static volatile int epoch;
        static int workers;

        // ------------------------------------------------------------------ the book of sounds

        static void Enter(Reach reach, float gain, float gap, float wander, int takes, params string[] ids)
        {
            foreach (string id in ids)
            {
                Book[id] = new Entry { Reach = reach, Gain = gain, Gap = gap, Wander = wander, Takes = takes };
                toProbe.Enqueue(id);
            }
        }

        static void WriteBook()
        {
            Book.Clear();
            toProbe.Clear();
            // In the order they are wanted: the first steps first, the beds last.
            Enter(Reach.Near, .8f, .03f, 0f, 1, "ui");
            Enter(Reach.Near, .34f, .12f, .08f, 3, "step_knight");
            Enter(Reach.Mid, .6f, .1f, .06f, 3, "step_wood");
            Enter(Reach.Near, .5f, .08f, .07f, 2, "swing");
            Enter(Reach.Near, .8f, .05f, .07f, 2, "hit_flesh", "hit_steel", "hit_wood");
            Enter(Reach.Near, .7f, .12f, .05f, 1, "heavy", "roll", "block", "parry");
            Enter(Reach.Near, .65f, .25f, .08f, 2, "runner", "wight");
            Enter(Reach.Near, .7f, .2f, .02f, 1, "draught", "gather", "mend");
            Enter(Reach.Mid, .9f, .15f, .04f, 1, "ballista", "ram", "leap");
            Enter(Reach.Far, .75f, .14f, .06f, 2, "step_giant");
            Enter(Reach.Far, 1f, .2f, .04f, 1, "stomp", "trample", "toll");
            Enter(Reach.Far, 1f, 1.5f, .03f, 1, "roar_vharn", "roar_ossuar", "roar_eldrith");
            Enter(Reach.Far, 1f, 1f, 0f, 1, "topple", "slain", "fallen");
            Enter(Reach.Near, .8f, .5f, 0f, 1, "shrine", "levelup", "quest");
            Enter(Reach.Near, .5f, 0f, 0f, 1, "wind_loop");
            Enter(Reach.Near, 1f, 0f, 0f, 0, "music_vharn", "music_ossuar", "music_eldrith");   // recordings only
            Enter(Reach.Near, 1f, 0f, 0f, 1, "music_march", "music_giant");
        }

        /// <summary>What to play for a giant's own theme when nobody has recorded one.</summary>
        static string Standing(string id)
        {
            switch (id)
            {
                case "music_vharn": case "music_ossuar": case "music_eldrith": return "music_giant";
                default: return null;
            }
        }

        // ------------------------------------------------------------------ public face

        public static void Init()
        {
            if (root != null) return;
            Forget();
            WriteBook();

            root = new GameObject("Sound");
            if (Application.isPlaying) UnityEngine.Object.DontDestroyOnLoad(root);

            falloff = new[] { Falloff(Reach.Near), Falloff(Reach.Mid), Falloff(Reach.Far) };
            pool = new AudioSource[Voices];
            started = new float[Voices];
            tuned = new Reach[Voices];
            for (int i = 0; i < Voices; i++)
            {
                pool[i] = Source(root, 128);
                pool[i].spatialBlend = 1f;
                pool[i].rolloffMode = AudioRolloffMode.Custom;
                Tune(i, Reach.Near);
            }
            flat = Source(root, 40);
            voice = Source(root, 10);
            music = new Deck(root);
            bed = new Deck(root);
            AudioSettings.OnAudioConfigurationChanged += OnDevice;
        }

        static void OnDevice(bool changed) { deviceChanged = true; }

        /// <summary>A new output device can empty clips that were made from script, so make them again.</summary>
        static void Remake()
        {
            deviceChanged = false;
            epoch++;
            string id; while (toMake.TryDequeue(out id)) { }
            Pcm pcm; while (made.TryDequeue(out pcm)) { }
            music.Reset();
            bed.Reset();
            foreach (AudioSource s in pool) { s.Stop(); s.clip = null; }
            foreach (Entry e in Book.Values)
            {
                if (e.Synthetic) foreach (AudioClip clip in e.Clips) UnityEngine.Object.Destroy(clip);
                e.Clips.Clear();
                e.Synthetic = false;
            }
            WriteBook();
        }

        static void Tune(int slot, Reach reach)
        {
            AudioSource s = pool[slot];
            tuned[slot] = reach;
            s.maxDistance = Range[(int)reach];
            s.minDistance = FullWithin[(int)reach];
            s.spread = reach == Reach.Far ? 70f : reach == Reach.Mid ? 30f : 0f;    // giants fill the sky, not a point
            s.priority = reach == Reach.Far ? 64 : 128;
            s.SetCustomCurve(AudioSourceCurveType.CustomRolloff, falloff[(int)reach]);
        }

        /// <summary>A sound in the world. Skipped when out of earshot, not ready yet, or played a moment ago.</summary>
        public static void Play(string id, Vector3 at, float volume = 1, float pitch = 1)
        {
            if (Bed(id, volume)) return;
            Entry e;
            if (!Ready(id, out e)) return;
            float range = Range[(int)e.Reach], away = 0f;
            Transform listener = Ear();
            if (listener != null)
            {
                away = Vector3.Distance(listener.position, at);
                if (away >= range) return;
            }
            int slot = FreeSlot(listener, away / range);
            if (slot < 0) return;

            AudioSource s = pool[slot];
            s.Stop();
            s.transform.position = at;
            s.clip = Choose(e);
            s.volume = Mathf.Clamp01(e.Gain * volume * Master);
            s.pitch = pitch * UnityEngine.Random.Range(1f - e.Wander, 1f + e.Wander);
            if (tuned[slot] != e.Reach) Tune(slot, e.Reach);
            s.Play();
            started[slot] = Time.unscaledTime;
            e.Last = Time.unscaledTime;
        }

        /// <summary>A sound with no place in the world: menus, toasts, the player's own stings.</summary>
        public static void Ui(string id, float volume = 1)
        {
            if (Bed(id, volume)) return;
            Entry e;
            if (!Ready(id, out e)) return;
            flat.PlayOneShot(Choose(e), Mathf.Clamp01(e.Gain * volume * Master));
            e.Last = Time.unscaledTime;
        }

        /// <summary>Crossfades to a track; null fades to silence. Asking for the current track again does nothing.</summary>
        public static void Music(string id)
        {
            if (music != null) music.Wanted = string.IsNullOrEmpty(id) ? null : id;
        }

        /// <summary>Crossfades the background bed ("wind_loop"); null fades it out. Safe to call every frame to ride the volume.</summary>
        public static void Ambience(string id, float volume = 1)
        {
            if (bed == null) return;
            bed.Wanted = string.IsNullOrEmpty(id) ? null : id;
            bed.Level = volume;
        }

        /// <summary>
        /// Speaks a line if it has been recorded. False if there is no recording, or somebody is already talking.
        /// </summary>
        public static bool Say(string lineId)
        {
            if (voice == null || string.IsNullOrEmpty(lineId) || Speaking || silentLines.Contains(lineId)) return false;
            var clip = Resources.Load<AudioClip>("Audio/" + lineId);
            if (clip == null) { silentLines.Add(lineId); return false; }
            voice.clip = clip;
            voice.volume = Mathf.Clamp01(VoiceLevel * Master);
            voice.Play();
            return true;
        }

        public static void Tick()
        {
            if (root == null) return;
            if (deviceChanged) Remake();

            // Look for one recording a frame; hand whatever is missing to the workers.
            if (toProbe.Count > 0) Probe(toProbe.Dequeue());
            Pcm pcm;
            for (int i = 0; i < ClipsPerFrame && made.TryDequeue(out pcm); i++)
            {
                if (pcm.Epoch != epoch) { i--; continue; }
                var clip = AudioClip.Create(pcm.Id, pcm.Samples.Length, 1, Synth.Rate, false);
                clip.SetData(pcm.Samples, 0);
                Entry e = Book[pcm.Id];
                e.Clips.Add(clip);
                e.Synthetic = true;
                if (pcm.Samples.Length > Synth.Rate * 4) break;                     // a long one is enough for this frame
            }

            float dt = Mathf.Min(Time.unscaledDeltaTime, .1f);
            duck = Mathf.MoveTowards(duck, Speaking ? .45f : 1f, dt * 1.6f);
            if (Speaking) voice.volume = Mathf.Clamp01(VoiceLevel * Master);
            music.Tick(dt, MusicLevel * Master * duck);
            bed.Tick(dt, Master * Mathf.Lerp(1f, duck, .5f));
        }

        // ------------------------------------------------------------------ choosing

        static bool Ready(string id, out Entry e)
        {
            e = null;
            if (root == null || string.IsNullOrEmpty(id) || !Book.TryGetValue(id, out e)) return false;
            return e.Clips.Count > 0 && Time.unscaledTime - e.Last >= e.Gap;
        }

        /// <summary>Beds loop, so they never go through the one-shot pool however they are asked for.</summary>
        static bool Bed(string id, float volume)
        {
            if (id == null || !id.EndsWith("_loop", StringComparison.Ordinal)) return false;
            Ambience(id, volume);
            return true;
        }

        /// <summary>Any take but the last one heard.</summary>
        static AudioClip Choose(Entry e)
        {
            int n = e.Clips.Count, i = 0;
            if (n > 1)
            {
                i = e.Previous < 0 || e.Previous >= n ? UnityEngine.Random.Range(0, n) : UnityEngine.Random.Range(0, n - 1);
                if (e.Previous >= 0 && e.Previous < n && i >= e.Previous) i++;
            }
            e.Previous = i;
            return e.Clips[i];
        }

        /// <summary>An idle source, or else the faintest-looking one if it matters less than the newcomer. -1 to give up.</summary>
        static int FreeSlot(Transform listener, float reach)
        {
            int worst = -1;
            float most = reach;
            for (int i = 0; i < Voices; i++)
            {
                if (!pool[i].isPlaying) return i;
                float far = listener == null ? 0f : Vector3.Distance(listener.position, pool[i].transform.position) / pool[i].maxDistance;
                float score = far + (Time.unscaledTime - started[i]) * .35f - (tuned[i] == Reach.Far ? 1f : 0f);   // lose tails first, giants last
                if (score > most) { most = score; worst = i; }
            }
            return worst;
        }

        static Transform Ear()
        {
            if (ear != null && ear.gameObject.activeInHierarchy) return ear;
            Camera cam = Camera.main;
            ear = cam != null ? cam.transform : null;
            return ear;
        }

        // ------------------------------------------------------------------ finding and making clips

        static void Probe(string id)
        {
            Entry e = Book[id];
            var clip = Resources.Load<AudioClip>("Audio/" + id);
            if (clip != null) e.Clips.Add(clip);
            for (int i = 1; i <= MaxTakes; i++)
            {
                clip = Resources.Load<AudioClip>("Audio/" + id + "_" + i);
                if (clip == null) break;
                e.Clips.Add(clip);
            }
            if (e.Clips.Count > 0 || e.Takes == 0) return;

            for (int i = 1; i <= e.Takes; i++)
            {
                string take = i == 1 ? id : id + "_" + i;
                Book[take] = e;                                                      // takes share the one entry
                toMake.Enqueue(take);
            }
            Hire();
        }

        static void Hire()
        {
#if UNITY_WEBGL && !UNITY_EDITOR
            string id;                                                               // no threads in a browser
            while (toMake.TryDequeue(out id)) made.Enqueue(new Pcm { Epoch = epoch, Id = id, Samples = Synth.Make(id) });
#else
            int now = epoch;
            while (true)
            {
                int busy = System.Threading.Volatile.Read(ref workers);
                if (busy >= 2) return;
                if (System.Threading.Interlocked.CompareExchange(ref workers, busy + 1, busy) == busy) Task.Run(() => Work(now));
            }
#endif
        }

        static void Work(int mine)
        {
            try
            {
                string id;
                while (mine == epoch && toMake.TryDequeue(out id))
                {
                    float[] samples = Synth.Make(id);
                    if (samples != null) made.Enqueue(new Pcm { Epoch = mine, Id = id, Samples = samples });
                }
            }
            catch (Exception ex) { Debug.LogException(ex); }
            finally { System.Threading.Interlocked.Decrement(ref workers); }
            if (!toMake.IsEmpty) Hire();                                             // something arrived as this worker was leaving
        }

        /// <summary>Statics outlive play mode when domain reload is switched off; start clean regardless.</summary>
        [RuntimeInitializeOnLoadMethod(RuntimeInitializeLoadType.SubsystemRegistration)]
        static void Forget()
        {
            epoch++;
            AudioSettings.OnAudioConfigurationChanged -= OnDevice;
            deviceChanged = false;
            string id; while (toMake.TryDequeue(out id)) { }
            Pcm pcm; while (made.TryDequeue(out pcm)) { }
            Book.Clear();
            toProbe.Clear();
            silentLines.Clear();
            root = null; pool = null; flat = null; voice = null; music = null; bed = null; ear = null;
            duck = 1f;
        }

        static AudioSource Source(GameObject parent, int priority)
        {
            var go = new GameObject("Source");
            go.transform.SetParent(parent.transform, false);
            var s = go.AddComponent<AudioSource>();
            s.playOnAwake = false;
            s.dopplerLevel = 0f;
            s.spatialBlend = 0f;
            s.priority = priority;
            return s;
        }

        /// <summary>
        /// Inverse-distance loss, as in open air, but eased so it truly reaches silence at the edge.
        /// Time runs 0..1 over the source's maxDistance.
        /// </summary>
        static AnimationCurve Falloff(Reach reach)
        {
            float near = FullWithin[(int)reach] / Range[(int)reach];
            var keys = new Keyframe[14];
            for (int i = 0; i < keys.Length; i++)
            {
                float x = i == 0 ? 0f : near * Mathf.Pow(1f / near, (i - 1) / (keys.Length - 2f));
                float y = x <= near ? 1f : Mathf.Pow(near / x, .8f) * (1f - Mathf.Pow(x, 3f));
                keys[i] = new Keyframe(x, y);
            }
            var curve = new AnimationCurve(keys);
            for (int i = 0; i < keys.Length; i++) curve.SmoothTangents(i, 0f);
            return curve;
        }

        // ------------------------------------------------------------------ music and beds

        /// <summary>
        /// Two sources that trade places. Synthetic tracks loop seamlessly by themselves; a recorded track has a
        /// beginning, an end and codec padding, so it is faded over its own opening instead of being looped raw.
        /// </summary>
        sealed class Deck
        {
            public string Wanted;
            public float Level = 1f;

            readonly AudioSource[] src = new AudioSource[2];
            readonly float[] fade = new float[2], rate = new float[2], gain = new float[2];
            readonly bool[] leaving = new bool[2];
            int on;
            string playing;

            public Deck(GameObject parent) { for (int i = 0; i < 2; i++) src[i] = Source(parent, 0); }

            public void Reset()
            {
                for (int i = 0; i < 2; i++) { src[i].Stop(); src[i].clip = null; fade[i] = 0f; leaving[i] = false; }
                playing = null;
            }

            public void Tick(float dt, float level)
            {
                if (Wanted == null)
                {
                    if (playing != null) { Leave(on, CrossFade); playing = null; }
                }
                else if (Wanted != playing) Change();
                else if (!src[on].loop && (!src[on].isPlaying || src[on].clip.length - src[on].time < Overlap))
                {
                    Entry e = Find(Wanted);
                    AudioClip next = e != null ? Choose(e) : src[on].clip;
                    Leave(on, Overlap);
                    on = 1 - on;
                    Begin(next, false, gain[1 - on], Overlap);
                }

                for (int i = 0; i < 2; i++)
                {
                    if (src[i].clip == null) continue;
                    fade[i] = Mathf.MoveTowards(fade[i], leaving[i] ? 0f : 1f, dt * rate[i]);
                    src[i].volume = Mathf.Clamp01(Mathf.Sin(fade[i] * Mathf.PI * .5f) * gain[i] * Level * level);     // equal power
                    if (leaving[i] && fade[i] <= 0f) { src[i].Stop(); src[i].clip = null; }
                }
            }

            void Change()
            {
                Entry e = Find(Wanted);
                if (e == null) return;                                               // not ready; ask again next frame
                if (playing != null && e.Clips.Contains(src[on].clip)) { playing = Wanted; return; }
                int next = src[on].clip == null ? on : 1 - on;
                if (src[next].clip != null) { rate[next] = 3f; return; }             // still clearing the last change: hurry it out
                if (src[on].clip != null) Leave(on, CrossFade);
                on = next;
                Begin(Choose(e), e.Synthetic, e.Gain, CrossFade);
                playing = Wanted;
            }

            static Entry Find(string id)
            {
                Entry e;
                if (Book.TryGetValue(id, out e) && e.Clips.Count > 0) return e;
                string other = Standing(id);
                return other != null && Book.TryGetValue(other, out e) && e.Clips.Count > 0 ? e : null;
            }

            void Leave(int i, float seconds) { leaving[i] = true; rate[i] = 1f / seconds; }

            void Begin(AudioClip clip, bool seamless, float level, float seconds)
            {
                src[on].Stop();
                src[on].clip = clip;
                src[on].loop = seamless || clip.length < Overlap * 3f;
                src[on].time = 0f;
                src[on].volume = 0f;
                src[on].Play();
                gain[on] = level;
                fade[on] = 0f;
                rate[on] = 1f / seconds;
                leaving[on] = false;
            }
        }
    }
}
