using System;
using System.Collections.Generic;

namespace Wealdfall
{
    /// <summary>
    /// Procedural stand-ins for every sound in the game: pure C#, deterministic, mono, thread-safe.
    /// Any id may carry a numbered suffix ("step_wood_2") to get another take of the same sound.
    /// Everything comes out near full scale; relative loudness lives in <see cref="Sound"/>.
    /// </summary>
    public static class Synth
    {
        public const int Rate = 32000;

        delegate Tape Recipe(int seed);

        static readonly Dictionary<string, Recipe> Recipes = new Dictionary<string, Recipe>
        {
            // walkers and giants afoot
            { "step_wood", StepWood }, { "step_giant", StepGiant }, { "step_knight", StepKnight },
            // walker arms
            { "ballista", Ballista }, { "ram", Ram }, { "leap", Leap },
            // blows
            { "hit_wood", HitWood }, { "hit_flesh", HitFlesh }, { "hit_steel", HitSteel },
            { "swing", Swing }, { "heavy", Heavy }, { "block", Block }, { "parry", Parry }, { "roll", Roll },
            // throats
            { "roar_vharn", RoarVharn }, { "roar_ossuar", RoarOssuar }, { "roar_eldrith", RoarEldrith },
            { "runner", Runner }, { "wight", Wight },
            // giant attacks and ends
            { "toll", Toll }, { "trample", Trample }, { "stomp", Stomp }, { "topple", Topple },
            { "slain", Slain }, { "fallen", Fallen },
            // the warden's small business
            { "draught", Draught }, { "gather", Gather }, { "mend", Mend }, { "shrine", Shrine },
            { "levelup", LevelUp }, { "ui", Ui }, { "quest", Quest },
            // beds
            { "wind_loop", WindLoop }, { "music_march", MusicMarch }, { "music_giant", MusicGiant },
        };

        public static readonly string[] Ids = new List<string>(Recipes.Keys).ToArray();

        /// <summary>Mono samples in [-1,1] at <see cref="Rate"/>, or null for an id nobody knows.</summary>
        public static float[] Make(string id)
        {
            if (string.IsNullOrEmpty(id)) return null;
            Recipe recipe;
            if (!Recipes.TryGetValue(id, out recipe))
            {
                int cut = id.LastIndexOf('_'), take;
                if (cut < 1 || !int.TryParse(id.Substring(cut + 1), out take)) return null;
                if (!Recipes.TryGetValue(id.Substring(0, cut), out recipe)) return null;
            }
            uint hash = 2166136261;
            foreach (char c in id) hash = (hash ^ c) * 16777619;
            return recipe((int)hash).Buffer;
        }

        // ------------------------------------------------------------------ footfalls

        static Tape StepWood(int seed)
        {
            var t = new Tape(1.5, seed);
            t.Thump(.03, 105 * t.R(.92, 1.1), 44, .05, .17, 1, 2.2);
            t.Noise(.026, .11, C(0, 0, .05, 1, .3, .35, 1, 0), C(0, 1500, 1, 240), .8, Low, .75);
            t.Ring(.03, .9, Wood, 260 * t.R(.9, 1.12), .085);
            t.Noise(.04, .45, C(0, 0, .08, 1, 1, 0), C(0, 900, 1, 300), .7, Low, .3);        // turf giving way
            t.Creak(.12, .55, C(0, 18, .4, 46, 1, 12), 330 * t.R(.85, 1.15), .3);            // knee joint loading
            t.Grains(.06, .5, C(0, 60, 1, 0), 500, 2400, .004, .014, .07);
            t.Reverb(.16, .8, .45);
            return t.Finish(.95, 1.5);
        }

        static Tape StepGiant(int seed)
        {
            var t = new Tape(2.8, seed);
            t.Thump(.04, 88 * t.R(.92, 1.08), 27, .09, .42, 1, 3.2);
            t.Thump(.05, 150, 52, .04, .16, .5, 2.4);
            t.Noise(.034, .34, C(0, 0, .03, 1, .25, .4, 1, 0), C(0, 2200, 1, 260), .7, Low, 1.3);
            t.Ring(.036, .35, Wood, 190 * t.R(.9, 1.1), .06);
            t.Noise(.06, 1.5, C(0, 0, .06, 1, .3, .45, 1, 0), C(0, 800, 1, 180), .7, Low, 1);
            t.Grains(.12, 1.5, C(0, 130, .3, 70, 1, 0), 300, 2300, .006, .03, .26);          // clods and shale
            t.Reverb(.3, 1.9, .5);
            return t.Finish(.97, 2.1);
        }

        static Tape StepKnight(int seed)
        {
            var t = new Tape(.42, seed);
            t.Thump(.012, 170 * t.R(.9, 1.1), 85, .02, .035, .7, 1.6);
            t.Noise(.008, .07, C(0, 0, .1, 1, 1, 0), C(0, 1500, 1, 420), .8, Low, .7);
            t.Noise(.03, .16, C(0, 0, .15, 1, 1, 0), C(0, 3400, 1, 1700), .9, Band, .28);    // grit under the sole
            t.Grains(.02, .16, C(0, 70, 1, 10), 2300, 5600, .006, .024, .07);                // mail
            return t.Finish(.9, 1.3);
        }

        // ------------------------------------------------------------------ walker arms

        static Tape Ballista(int seed)
        {
            var t = new Tape(1.9, seed);
            t.Noise(.006, .03, C(0, 0, .1, 1, 1, 0), C(0, 4200, 1, 1200), .8, Low, .9);      // trigger pin
            t.Ring(.012, .9, Wood, 260, .07);
            t.Thump(.014, 190, 62, .05, .13, .95, 2.4);
            for (int i = 0; i < 3; i++) t.Pluck(.012 + i * .004, 58 * (1 + i * .013), .5, .24, .5);  // cords
            t.Noise(.03, .75, C(0, 0, .07, 1, .4, .3, 1, 0), C(0, 1900, .3, 900, 1, 320), 1.7, Band, .85);
            t.Creak(.3, .6, C(0, 34, 1, 7), 290, .13);
            t.Reverb(.22, 1.2, .4);
            return t.Finish(.95, 1.6);
        }

        static Tape Ram(int seed)
        {
            var t = new Tape(2.2, seed);
            t.Thump(.03, 140, 44, .06, .24, .9, 3);
            t.Noise(.024, .2, C(0, 0, .04, 1, .3, .4, 1, 0), C(0, 3200, 1, 260), .8, Low, 1);
            t.Ring(.03, 1.3, Wood, 205, .11);
            t.Ring(.033, .3, Iron, 340, .34);
            t.Grains(.05, .7, C(0, 190, .2, 90, 1, 0), 380, 3400, .004, .02, .2);            // splinters
            t.Creak(.2, .8, C(0, 50, .3, 30, 1, 8), 210, .16);
            t.Reverb(.26, 1.5, .45);
            return t.Finish(.96, 2);
        }

        static Tape Leap(int seed)
        {
            var t = new Tape(1.7, seed);
            t.Creak(0, .32, C(0, 14, 1, 85), 240, .5);                                       // timbers coil
            t.Thump(.3, 72, 118, .07, .15, .8, 2);
            t.Ring(.3, .5, Wood, 185, .08);
            t.Noise(.27, 1.1, C(0, 0, .18, 1, .5, .4, 1, 0), C(0, 260, .25, 900, 1, 230), 1.1, Band, 1.1);
            t.Grains(.32, .7, C(0, 90, 1, 0), 600, 2600, .003, .012, .1);
            t.Rune(.28, 1.1, 146.8, .16);
            t.Reverb(.2, 1.2, .45);
            return t.Finish(.93, 1.5);
        }

        // ------------------------------------------------------------------ blows

        static Tape HitWood(int seed)
        {
            var t = new Tape(.95, seed);
            t.Thump(.01, 210 * t.R(.92, 1.1), 90, .03, .07, .8, 2);
            t.Noise(.006, .06, C(0, 0, .06, 1, 1, 0), C(0, 4200, 1, 700), .8, Low, .9);
            t.Ring(.01, 1.4, Wood, 340 * t.R(.88, 1.14), .06);
            t.Grains(.02, .32, C(0, 170, 1, 0), 900, 4600, .003, .012, .2);
            t.Reverb(.13, .7, .4);
            return t.Finish(.93, 1.7);
        }

        static Tape HitFlesh(int seed)
        {
            var t = new Tape(.7, seed);
            t.Thump(.01, 210 * t.R(.9, 1.12), 74, .035, .07, 1, 2.6);
            t.Noise(.006, .09, C(0, 0, .06, 1, 1, 0), C(0, 1900, 1, 300), .9, Low, .95);
            // Wet tearing: a noise band broken up by fast random flutter.
            for (int i = 0; i < 6; i++)
                t.Noise(.02 + i * .021 + t.R(0, .008), .035, C(0, 0, .3, 1, 1, 0),
                        C(0, t.R(900, 2400), 1, t.R(400, 900)), 2.2, Band, 1.1 - i * .12);
            t.Reverb(.08, .5, .6);
            return t.Finish(.93, 1.9);
        }

        static Tape HitSteel(int seed)
        {
            var t = new Tape(1.1, seed);
            t.Noise(.004, .03, C(0, 0, .05, 1, 1, 0), C(0, 8000, 1, 2500), .7, Low, .9);
            t.Thump(.006, 260, 130, .02, .04, .5, 1.7);
            t.Ring(.006, .75, Iron, 620 * t.R(.9, 1.12), .16);
            t.Ring(.012, .3, Iron, 1130 * t.R(.9, 1.1), .09);
            t.Reverb(.14, .9, .3);
            return t.Finish(.92, 1.6);
        }

        static Tape Swing(int seed)
        {
            var t = new Tape(.42, seed);
            double k = t.R(.9, 1.12);
            t.Noise(0, .36, C(0, 0, .45, 1, .62, .7, 1, 0), C(0, 420 * k, .5, 1900 * k, 1, 650 * k), 1.9, Band, 1);
            t.Noise(.05, .26, C(0, 0, .5, 1, 1, 0), C(0, 2600 * k, .5, 5200 * k, 1, 2400 * k), 2.4, Band, .3);
            return t.Finish(.85, 1.2);
        }

        static Tape Heavy(int seed)
        {
            var t = new Tape(.8, seed);
            double k = t.R(.92, 1.1);
            t.Noise(0, .7, C(0, 0, .5, 1, .68, .6, 1, 0), C(0, 160 * k, .52, 950 * k, 1, 220 * k), 1.6, Band, 1);
            t.Noise(.1, .5, C(0, 0, .5, 1, 1, 0), C(0, 900 * k, .5, 2700 * k, 1, 1000 * k), 2, Band, .35);
            t.Thump(.26, 62, 92, .12, .1, .35, 1.4);
            return t.Finish(.9, 1.3);
        }

        static Tape Block(int seed)
        {
            var t = new Tape(.95, seed);
            t.Thump(.01, 175, 72, .03, .09, 1, 2.3);
            t.Noise(.006, .07, C(0, 0, .05, 1, 1, 0), C(0, 3000, 1, 500), .8, Low, .85);
            t.Ring(.01, 1.1, Wood, 270 * t.R(.9, 1.1), .065);
            t.Ring(.012, .28, Iron, 510 * t.R(.92, 1.1), .12);                               // rim and boss
            t.Grains(.03, .22, C(0, 70, 1, 0), 1800, 4200, .005, .02, .1);
            t.Reverb(.13, .8, .4);
            return t.Finish(.93, 1.7);
        }

        static Tape Parry(int seed)
        {
            var t = new Tape(2.1, seed);
            t.Noise(.004, .025, C(0, 0, .04, 1, 1, 0), C(0, 10000, 1, 4000), .7, Low, .8);
            t.Thump(.005, 320, 110, .03, .07, .6, 2);
            t.Ring(.005, .7, Iron, 880 * t.R(.96, 1.05), .5);
            t.Ring(.007, .4, Iron, 1318 * t.R(.97, 1.04), .38);
            t.Noise(.02, .5, C(0, 0, .1, 1, 1, 0), C(0, 3200, 1, 7000), 3, Band, .22);       // edge sliding off edge
            t.Reverb(.26, 1.7, .22);
            return t.Finish(.92, 1.5);
        }

        static Tape Roll(int seed)
        {
            var t = new Tape(.75, seed);
            t.Noise(0, .5, C(0, 0, .25, 1, .5, .5, .7, .85, 1, 0), C(0, 700, .5, 1500, 1, 500), .9, Band, .9);
            t.Thump(.12, 120, 66, .04, .07, .75, 1.8);
            t.Thump(.36, 135, 74, .03, .05, .6, 1.8);
            t.Grains(.05, .5, C(0, 40, .5, 90, 1, 0), 1900, 5200, .006, .024, .1);
            return t.Finish(.88, 1.4);
        }

        // ------------------------------------------------------------------ throats

        static Tape RoarVharn(int seed)
        {
            var t = new Tape(5.2, seed);
            // Two throats, a fourth of a tone apart, tearing at each other.
            t.Voice(.02, 3.7, C(0, 48, .12, 78, .35, 104, .6, 90, 1, 38), C(0, 0, .05, .5, .18, 1, .6, .9, 1, 0),
                    C(0, .65, .2, 1.15, .6, 1.05, 1, .6), new double[] { 420, 980, 2150, 3300 }, .75, .5, .55, 1);
            t.Voice(.06, 3.5, C(0, 71, .15, 121, .4, 158, .65, 131, 1, 52), C(0, 0, .15, .7, .3, 1, .55, .7, 1, 0),
                    C(0, .7, .25, 1.2, 1, .7), new double[] { 610, 1340, 2650, 3900 }, .9, .8, .7, .55);
            t.Thump(.05, 74, 38, .8, .9, .35, 2);
            // The portcullis in his jaw shakes with it.
            t.Grains(.35, 3, C(0, 8, .3, 34, .7, 22, 1, 0), 420, 1900, .03, .16, .24);
            t.Ring(.42, .22, Iron, 190, .8);
            t.Ring(1.9, .15, Iron, 236, .7);
            t.Reverb(.34, 2.6, .4);
            return t.Finish(.97, 2.3);
        }

        static Tape RoarOssuar(int seed)
        {
            var t = new Tape(7, seed);
            // A long horn-like lament rather than a bellow; the chest does most of the talking.
            t.Voice(.05, 5, C(0, 41, .2, 52, .45, 73, .6, 69, 1, 34), C(0, 0, .16, .7, .45, 1, .7, .8, 1, 0),
                    C(0, .6, .45, 1.05, 1, .55), new double[] { 290, 560, 1080, 1900 }, .3, .3, .45, 1);
            t.Voice(.4, 4.3, C(0, 82, .4, 147, .55, 139, 1, 66), C(0, 0, .4, 1, .6, .7, 1, 0),
                    C(0, .7, .5, 1.1, 1, .7), new double[] { 340, 760, 1500, 2300 }, .15, .35, .2, .6);
            t.Noise(.1, 4.6, C(0, 0, .4, 1, 1, 0), C(0, 160, .5, 340, 1, 120), .8, Low, .5);
            t.Grains(.5, 4, C(0, 10, .4, 45, 1, 0), 160, 900, .01, .05, .12);                // tombs shifting on his back
            t.Bell(1.3, 196, .16, 2.4);
            t.Bell(3.1, 196, .1, 2.2);
            t.Reverb(.44, 4, .5);
            return t.Finish(.96, 2, .25);
        }

        static Tape RoarEldrith(int seed)
        {
            var t = new Tape(5.4, seed);
            t.Voice(.02, 3.4, C(0, 92, .1, 185, .3, 236, .5, 207, .75, 151, 1, 64), C(0, 0, .06, .8, .3, 1, .6, .75, 1, 0),
                    C(0, .8, .25, 1.3, .7, 1, 1, .7), new double[] { 560, 1420, 2900, 4300 }, .85, .7, .5, 1);
            t.Voice(.05, 3.3, C(0, 65, .15, 131, .35, 168, .6, 140, 1, 45), C(0, 0, .2, 1, .6, .9, 1, 0),
                    C(0, .7, .3, 1.1, 1, .6), new double[] { 390, 1050, 2200, 3500 }, .6, .5, .6, .75);
            t.Grains(0, 4, C(0, 50, .3, 260, .7, 160, 1, 0), 2200, 6800, .0015, .006, .2);   // thorns rattling
            t.Noise(.1, 3.6, C(0, 0, .3, 1, .6, .6, 1, 0), C(0, 3000, .4, 5200, 1, 2600), 1.2, Band, .2);
            t.Bell(1.15, 174.6, .2, 2);
            t.Reverb(.34, 2.6, .35);
            return t.Finish(.96, 2.2);
        }

        static Tape Runner(int seed)
        {
            var t = new Tape(1.2, seed);
            double k = t.R(.9, 1.12);
            t.Voice(.01, .62, C(0, 240 * k, .15, 610 * k, .4, 540 * k, .7, 690 * k, 1, 210 * k), C(0, 0, .08, 1, .7, .8, 1, 0),
                    C(0, .8, .3, 1.2, 1, .8), new double[] { 1150, 2300, 3700, 5200 }, .9, .7, .6, 1);
            for (int i = 0; i < 5; i++)                                                      // throat clicks
                t.Ring(.6 + i * .055 + t.R(0, .012), .6, Wood, 760 * k, .012);
            t.Reverb(.16, 1, .35);
            return t.Finish(.92, 1.9);
        }

        static Tape Wight(int seed)
        {
            var t = new Tape(2.3, seed);
            double k = t.R(.92, 1.08);
            t.Voice(.02, 1.5, C(0, 62 * k, .3, 84 * k, .6, 71 * k, 1, 40 * k), C(0, 0, .25, 1, .6, .7, 1, 0),
                    C(0, .8, .5, 1.1, 1, .75), new double[] { 480, 1120, 2400, 3400 }, .55, 1.3, .7, .8);
            t.Noise(.1, 1.7, C(0, 0, .3, .8, .5, .4, .7, 1, 1, 0), C(0, 1300, .4, 2300, 1, 900), 3, Band, .6);
            t.Grains(.2, 1.3, C(0, 14, .5, 30, 1, 0), 900, 2600, .003, .01, .16);            // dry bone
            t.Reverb(.38, 2, .4);
            return t.Finish(.9, 1.8);
        }

        // ------------------------------------------------------------------ giant attacks and ends

        static Tape Toll(int seed)
        {
            var t = new Tape(6.5, seed);
            t.Noise(.006, .06, C(0, 0, .05, 1, 1, 0), C(0, 3800, 1, 600), .8, Low, .5);
            t.Thump(.01, 92, 46, .06, .25, .5, 2.4);
            t.Bell(.008, 146.8, 1.6, 4.6);
            t.Reverb(.3, 3.4, .35);
            return t.Finish(.95, 1.5);
        }

        static Tape Trample(int seed)
        {
            var t = new Tape(3.3, seed);
            double at = .03;
            for (int i = 0; i < 5; i++)
            {
                double g = .7 + .3 * i / 4.0;
                t.Thump(at, 92 * t.R(.88, 1.12), 31, .06, .22, g, 2.8);
                t.Noise(at, .22, C(0, 0, .04, 1, .3, .4, 1, 0), C(0, 2400, 1, 320), .7, Low, 1.1 * g);
                at += .3 + t.R(-.035, .035);
            }
            t.Noise(.05, 2.3, C(0, 0, .3, 1, .7, .7, 1, 0), C(0, 700, 1, 260), .7, Low, .8);
            t.Grains(.1, 2.2, C(0, 70, .6, 150, 1, 0), 300, 2600, .005, .026, .28);
            t.Reverb(.26, 1.7, .5);
            return t.Finish(.97, 2);
        }

        static Tape Stomp(int seed)
        {
            var t = new Tape(3.4, seed);
            t.Thump(.03, 118, 24, .12, .55, 1, 3.6);
            t.Thump(.034, 210, 60, .04, .18, .6, 2.6);
            t.Noise(.022, .3, C(0, 0, .03, 1, .25, .4, 1, 0), C(0, 3600, 1, 150), .7, Low, 1.1);
            t.Noise(.07, 2, C(0, 0, .05, 1, .3, .4, 1, 0), C(0, 1300, 1, 180), .7, Low, 1.2);
            t.Grains(.1, 1.9, C(0, 230, .25, 110, 1, 0), 280, 2900, .005, .035, .32);
            t.Reverb(.32, 2.3, .48);
            return t.Finish(.98, 2.4);
        }

        static Tape Topple(int seed)
        {
            var t = new Tape(6.2, seed);
            t.Voice(.05, 2, C(0, 74, .3, 66, 1, 29), C(0, 0, .15, .8, .6, 1, 1, 0), C(0, 1, 1, .55),
                    new double[] { 310, 720, 1500, 2600 }, .5, .5, .5, .7);
            t.Noise(.5, 1.6, C(0, 0, .85, 1, 1, 0), C(0, 140, 1, 620), .9, Band, .8);        // the air it displaces
            t.Thump(1.98, 105, 21, .2, .85, 1.25, 3.8);
            t.Thump(2, 180, 48, .06, .25, .7, 2.6);
            t.Noise(1.97, .5, C(0, 0, .03, 1, .3, .45, 1, 0), C(0, 3000, 1, 130), .7, Low, 1.3);
            t.Thump(2.62, 82, 28, .1, .4, .7, 2.8);                                          // the limbs land after
            t.Thump(3.05, 74, 30, .1, .3, .45, 2.6);
            t.Noise(2, 3, C(0, 0, .04, 1, .3, .4, 1, 0), C(0, 1300, 1, 180), .7, Low, 1.2);
            t.Grains(2.05, 2.9, C(0, 260, .25, 140, 1, 0), 260, 2800, .006, .04, .34);
            t.Reverb(.34, 2.8, .48);
            return t.Finish(.98, 2.3);
        }

        static Tape Slain(int seed)
        {
            var t = new Tape(8, seed);
            // D minor, laid down slowly: relief that cannot quite call itself triumph.
            t.Thump(.03, 78, 34, .1, .7, .8, 2.4);
            t.Bell(.02, 146.8, .45, 4);
            double[] low = { 73.42, 110, 146.83, 174.61 }, high = { 220, 293.66, 349.23 };
            foreach (double f in low) t.Brass(.05, 5.6, f, C(0, 0, .16, 1, .55, .7, 1, 0), .85, .26);
            for (int i = 0; i < high.Length; i++) t.Strings(.9 + i * .5, 5.2 - i * .4, high[i], C(0, 0, .35, 1, 1, 0), .15);
            t.Pluck(2.4, 293.66, .5, .3, 1.6); t.Pluck(3.2, 261.63, .5, .28, 1.6); t.Pluck(4, 220, .5, .32, 2);
            t.Reverb(.42, 4, .38);
            return t.Finish(.93, 1.5);
        }

        static Tape Fallen(int seed)
        {
            var t = new Tape(6.5, seed);
            t.Thump(.03, 70, 30, .16, .8, .9, 2.2);
            t.Thump(.85, 64, 29, .16, .7, .6, 2);                                            // last two heartbeats
            double[] from = { 73.42, 87.31, 110, 116.54 };
            foreach (double f in from) t.Strings(.1, 5.2, f, C(0, 0, .2, 1, .5, .7, 1, 0), .3, -.09);
            t.Noise(0, 5, C(0, 0, .3, 1, 1, 0), C(0, 900, 1, 140), .8, Low, .3);
            t.Bell(1.7, 110, .34, 3.4);
            t.Reverb(.46, 4, .5);
            return t.Finish(.9, 1.4);
        }

        // ------------------------------------------------------------------ the warden's small business

        static Tape Draught(int seed)
        {
            var t = new Tape(2.2, seed);
            t.Thump(.01, 330, 620, .02, .018, .9, 1.3);                                      // stopper
            t.Noise(.006, .03, C(0, 0, .1, 1, 1, 0), C(0, 3000, 1, 900), .9, Low, .5);
            double[] gulp = { .26, .5, .72 };
            foreach (double at in gulp)
            {
                t.Thump(at, 170 * t.R(.94, 1.06), 330, .06, .045, .8, 1.3);
                t.Noise(at, .1, C(0, 0, .4, 1, 1, 0), C(0, 480, 1, 1000), 4, Band, .5);
            }
            t.Rune(.85, 1.2, 220, .3);
            t.Reverb(.18, 1.2, .4);
            return t.Finish(.85, 1.3);
        }

        static Tape Gather(int seed)
        {
            var t = new Tape(.8, seed);
            t.Noise(0, .34, C(0, 0, .2, 1, .45, .3, .65, .8, 1, 0), C(0, 2400, .5, 4300, 1, 2200), 1.1, Band, .8);
            t.Grains(0, .4, C(0, 90, .5, 150, 1, 0), 1500, 5200, .001, .005, .2);
            t.Thump(.21, 280, 150, .02, .03, .5, 1.4);                                       // stem snaps
            t.Pluck(.3, 440, .35, .22, .4);
            t.Reverb(.14, .7, .4);
            return t.Finish(.8, 1.3);
        }

        static Tape Mend(int seed)
        {
            var t = new Tape(2.4, seed);
            double[] tap = { .02, .34, .62 };
            foreach (double at in tap)
            {
                t.Thump(at, 240, 120, .02, .05, .7, 1.8);
                t.Noise(at, .04, C(0, 0, .06, 1, 1, 0), C(0, 4000, 1, 900), .8, Low, .6);
                t.Ring(at, .7, Wood, 330 * t.R(.95, 1.06), .055);
                t.Ring(at, .12, Iron, 940 * t.R(.97, 1.03), .1);
            }
            t.Creak(.8, .45, C(0, 16, 1, 60), 300, .2);                                      // grain knitting shut
            t.Rune(.7, 1.6, 146.83, .5); t.Rune(.8, 1.5, 220, .3);
            t.Reverb(.22, 1.5, .4);
            return t.Finish(.88, 1.4);
        }

        static Tape Shrine(int seed)
        {
            var t = new Tape(7, seed);
            t.Bell(.01, 293.66, .62, 3.6);
            t.Bell(1.7, 220, .4, 3.4);
            t.Noise(.12, .8, C(0, 0, .15, 1, 1, 0), C(0, 500, .3, 1800, 1, 420), .9, Band, .4);  // wicks taking
            t.Grains(.3, 3.5, C(0, 22, 1, 4), 1800, 5200, .001, .004, .07);
            double[] chord = { 146.83, 220, 293.66, 440 };
            for (int i = 0; i < chord.Length; i++) t.Strings(.3 + .2 * i, 5.3, chord[i], C(0, 0, .35, 1, .6, .8, 1, 0), .15);
            t.Reverb(.46, 4, .3);
            return t.Finish(.88, 1.2);
        }

        static Tape LevelUp(int seed)
        {
            var t = new Tape(5, seed);
            double[] rise = { 146.83, 220, 293.66, 329.63, 440 };
            for (int i = 0; i < rise.Length; i++)
            {
                t.Pluck(.02 + i * .17, rise[i], .7, .5, 1.6);
                t.Strings(.05 + i * .17, 3.6 - i * .15, rise[i], C(0, 0, .3, 1, 1, 0), .16);
            }
            t.Brass(.7, 3, 73.42, C(0, 0, .25, 1, 1, 0), .7, .3);
            t.Bell(.88, 440, .2, 2.4);
            t.Thump(.86, 90, 45, .06, .35, .5, 1.8);
            t.Reverb(.38, 2.8, .3);
            return t.Finish(.88, 1.3);
        }

        static Tape Ui(int seed)
        {
            var t = new Tape(.16, seed);
            t.Thump(.004, 420, 250, .012, .018, .8, 1.3);
            t.Ring(.004, .5, Wood, 620, .018);
            t.Noise(.003, .015, C(0, 0, .15, 1, 1, 0), C(0, 3800, 1, 1600), .8, Low, .3);
            return t.Finish(.8, 1.1);
        }

        static Tape Quest(int seed)
        {
            var t = new Tape(4.2, seed);
            t.Thump(.01, 95, 55, .05, .25, .5, 1.8);
            t.Bell(.01, 220, .42, 2.8);
            t.Pluck(.3, 220, .6, .5, 1.6); t.Pluck(.62, 261.63, .6, .45, 1.6); t.Pluck(.94, 293.66, .6, .55, 2);
            t.Strings(.2, 3, 146.83, C(0, 0, .3, 1, 1, 0), .24);
            t.Reverb(.36, 2.6, .35);
            return t.Finish(.86, 1.3);
        }

        // ------------------------------------------------------------------ beds

        static Tape WindLoop(int seed)
        {
            var t = new Tape(8, seed, true);
            // Every curve ends where it began and every filter is run round the loop twice, so there is no seam.
            t.Noise(0, 8, C(0, .7, .2, 1, .45, .6, .7, .95, 1, .7), C(0, 210, .3, 330, .6, 190, 1, 210), .7, Low, 1);
            t.Noise(0, 8, C(0, .3, .15, .8, .35, .25, .6, 1, .8, .4, 1, .3), C(0, 420, .2, 760, .4, 390, .62, 940, .85, 460, 1, 420), 3.2, Band, .55);
            t.Noise(0, 8, C(0, .5, .3, .15, .55, .8, .75, .2, 1, .5), C(0, 1050, .3, 780, .55, 1500, .8, 900, 1, 1050), 5, Band, .22);
            t.Noise(0, 8, C(0, .4, .5, 1, 1, .4), C(0, 3400, .5, 4600, 1, 3400), .8, Band, .07);
            t.Reverb(.25, 1.6, .5);
            return t.Finish(.8, 1.1);
        }

        // D aeolian with a flattened second creeping in; 60 beats a minute, eight bars of four.
        static Tape MusicMarch(int seed)
        {
            var t = new Tape(32, seed, true);
            double[] hold = C(0, 0, .22, 1, .7, .85, 1, 0);
            // A bowed drone, always moving a little, never leaving D for long.
            t.Strings(0, 18, D2, hold, .5); t.Strings(15, 19, D2, hold, .5);
            t.Strings(1, 17, A2, hold, .27); t.Strings(16, 9, Bb2, hold, .25); t.Strings(23, 11, A2, hold, .27);
            t.Strings(5, 10, F3, hold, .13); t.Strings(13, 8, G3, hold, .12); t.Strings(19.5, 7, F3, hold, .12); t.Strings(25, 8, E3, hold, .11);
            t.Strings(7, 9, A3, hold, .07); t.Strings(14.5, 9, Bb3, hold, .07); t.Strings(22, 8, D3, hold, .1);
            t.Noise(0, 32, C(0, .5, .25, 1, .5, .4, .75, .9, 1, .5), C(0, 300, .5, 480, 1, 300), .7, Low, .1);

            t.Bell(.02, D3, .3, 5); t.Bell(16.02, A2, .24, 5); t.Bell(28, D3, .12, 4);

            // Gut strings, a few notes at a time, as if the player keeps stopping to listen.
            double[] tune =
            {
                2, D4, .9,   3, F4, .7,   3.5, E4, .6,   4, D4, .85,   6, A3, .8,
                9, G3, .7,   10, A3, .8,  11, C4, .75,   11.5, Bb3, .6, 12, A3, .85,
                17.5, D4, .6, 18, F4, .85, 19, G4, .8,   20, E4, .7,   20.5, F4, .55, 21, D4, .85,
                24, Bb3, .75, 25, A3, .7, 26, Eb4, .65,  27, D4, .9,   30, D3, .7,
            };
            for (int i = 0; i < tune.Length; i += 3)
                t.Pluck(tune[i] + t.R(.005, .03), tune[i + 1], .45, .34 * tune[i + 2], 2.2);

            double[] drum = { 0, 1, 7, .45, 8, .8, 15, .4, 16, 1, 22.5, .35, 23, .5, 24, .8, 31, .5 };
            for (int i = 0; i < drum.Length; i += 2) t.Drum(drum[i] + .01, 58, .3 * drum[i + 1]);

            t.Reverb(.4, 4.5, .42);
            return t.Finish(.82, 1.3);
        }

        // D phrygian, 80 beats a minute, eight bars of four.
        static Tape MusicGiant(int seed)
        {
            var t = new Tape(24, seed, true);
            const double beat = .75;
            // sixteen steps to the bar; digits are weight
            string[] deep =
            {
                "9000004070000400", "9000004070040060", "9000004070000400", "9004004080608070",
                "9000004070000400", "9000004070040060", "9004004070040400", "9060708090807090",
            };
            string[] taut =
            {
                "0000300000203000", "0000300200203020", "0000300000203000", "0000302000404050",
                "0020300200203000", "0020300200203023", "0020300200203020", "0030304040505060",
            };
            for (int bar = 0; bar < 8; bar++)
                for (int s = 0; s < 16; s++)
                {
                    double at = (bar * 4 + s * .25) * beat + t.R(.002, .012);
                    int d = deep[bar][s] - '0', h = taut[bar][s] - '0';
                    if (d > 0) t.Drum(at, 47 * t.R(.98, 1.02), .115 * d);
                    if (h > 0) t.Drum(at, 112 * t.R(.97, 1.03), .07 * h);
                }

            double[] swell = C(0, 0, .55, .75, .8, 1, 1, 0), stab = C(0, 0, .06, 1, .4, .5, 1, 0);
            double[] low = { D2, D2, Eb2, D2, D2, F2, Eb2, C2 };
            for (int bar = 0; bar < 8; bar++)
            {
                double at = bar * 4 * beat, f = low[bar];
                bool loud = bar % 4 == 3;
                t.Brass(at, 3.4, f, swell, loud ? 1 : .6, .34);
                t.Brass(at + .02, 3.4, f * 1.5, swell, loud ? .95 : .5, .2);
                if (loud) { t.Brass(at, 3.5, f * 2, swell, 1, .22); t.Brass(at, 3.5, f * 3, swell, .9, .12); }
                t.Strings(at - .3, 3.9, f * 4, swell, .1);
            }
            t.Brass(12, 1.6, D3, stab, 1, .26); t.Brass(12, 1.6, A2, stab, 1, .22);
            t.Brass(0, 1.8, D3, stab, 1, .3); t.Brass(0, 1.8, A2, stab, 1, .24); t.Brass(0, 1.8, F3, stab, .9, .14);
            t.Strings(6, 5.4, A3, swell, .09); t.Strings(6, 5.4, Bb3, swell, .09);           // a cluster that aches
            t.Strings(18, 5.6, D4, swell, .09); t.Strings(18, 5.6, Eb4, swell, .09);
            t.Ring(9, .14, Iron, 233, 1.1); t.Ring(21, .16, Iron, 233, 1.1); t.Ring(22.5, .12, Iron, 311, .9);
            t.Noise(20.8, 3.1, C(0, 0, .95, 1, 1, 0), C(0, 400, 1, 3600), .8, Band, .16);

            t.Reverb(.27, 2.6, .42);
            return t.Finish(.9, 1.9);
        }

        const double C2 = 65.41, D2 = 73.42, Eb2 = 77.78, F2 = 87.31, A2 = 110, Bb2 = 116.54, D3 = 146.83, E3 = 164.81,
                     F3 = 174.61, G3 = 196, A3 = 220, Bb3 = 233.08, C4 = 261.63, D4 = 293.66, Eb4 = 311.13, E4 = 329.63,
                     F4 = 349.23, G4 = 392;

        // ------------------------------------------------------------------ the instrument bench

        const int Low = 0, Band = 1;

        // Mode tables: ratio, relative decay, relative level.
        static readonly double[] Wood = { 1, 1, 1, 1.72, .62, .7, 2.63, .4, .5, 3.95, .26, .34, 5.6, .16, .2 };
        static readonly double[] Iron = { 1, 1, .8, 1.51, .85, .7, 2.32, .8, 1, 3.17, .6, .75, 4.29, .46, .6, 5.63, .33, .5, 7.41, .22, .35 };
        static readonly double[] BellModes =
            { .5, 1, .55, 1, .72, .8, 1.19, .62, .75, 1.5, .4, .4, 2, .48, .7, 2.51, .3, .34, 2.67, .26, .3, 3.01, .22, .36, 4.17, .14, .26, 5.43, .09, .2 };

        /// <summary>A breakpoint curve: x0, y0, x1, y1, … with x running 0 to 1.</summary>
        static double[] C(params double[] points) { return points; }

        static double At(double[] c, double x)
        {
            int last = c.Length - 2;
            if (x <= c[0]) return c[1];
            for (int i = 2; i <= last; i += 2)
                if (x < c[i]) return c[i - 1] + (c[i + 1] - c[i - 1]) * (x - c[i - 2]) / (c[i] - c[i - 2]);
            return c[last + 1];
        }

        /// <summary>One mono buffer and the things that can be struck, bowed or shouted into it.</summary>
        sealed class Tape
        {
            public readonly float[] Buffer;
            readonly int n;
            readonly bool loop;
            uint state;

            public Tape(double seconds, int seed, bool loop = false)
            {
                n = (int)(seconds * Rate);
                Buffer = new float[n];
                this.loop = loop;
                state = (uint)seed;
                if (state == 0) state = 1;
            }

            uint Next() { state ^= state << 13; state ^= state >> 17; state ^= state << 5; return state; }
            double White() { return Next() * (2.0 / uint.MaxValue) - 1; }
            public double R(double lo, double hi) { return lo + (hi - lo) * (Next() / (double)uint.MaxValue); }

            /// <summary>Adds a sample, wrapping round a loop and falling off the end of a one-shot.</summary>
            void Put(int i, double v)
            {
                if (loop) { i %= n; if (i < 0) i += n; }
                else if (i < 0 || i >= n) return;
                Buffer[i] += (float)v;
            }

            static int S(double seconds) { return (int)(seconds * Rate); }

            /// <summary>A body blow: a sine falling from f0 towards f1, driven so small speakers can hear it too.</summary>
            public void Thump(double at, double f0, double f1, double sweep, double decay, double gain, double drive)
            {
                int start = S(at), len = S(decay * 7), attack = S(.0025);
                double phase = 0, fall = Math.Exp(-1.0 / (sweep * Rate)), k = 1, env = 1, die = Math.Exp(-1.0 / (decay * Rate));
                double norm = gain / Math.Tanh(drive);
                for (int i = 0; i < len; i++)
                {
                    phase += 2 * Math.PI * (f1 + (f0 - f1) * k) / Rate;
                    k *= fall;
                    double a = i < attack ? i / (double)attack : 1;
                    Put(start + i, Math.Tanh(Math.Sin(phase) * env * drive) * a * norm);
                    env *= die;
                }
            }

            /// <summary>Struck resonances: one decaying sinusoid per mode, each starting from rest.</summary>
            public void Ring(double at, double gain, double[] modes, double f, double decay)
            {
                for (int m = 0; m < modes.Length; m += 3)
                    Mode(at, f * modes[m] * R(.994, 1.006), decay * modes[m + 1], gain * modes[m + 2] * .5);
            }

            void Mode(double at, double f, double decay, double gain)
            {
                if (f > Rate * .45) return;
                int start = S(at), len = S(decay * 7);
                double w = 2 * Math.PI * f / Rate, r = Math.Exp(-1.0 / (decay * Rate));
                double a = 2 * r * Math.Cos(w), b = r * r, y1 = 0, y2 = -Math.Sin(w) / r * gain;
                for (int i = 0; i < len; i++)
                {
                    double y = a * y1 - b * y2;
                    y2 = y1; y1 = y;
                    Put(start + i, y2);
                }
            }

            /// <summary>A cast bell: minor-third modes in slightly mistuned pairs so it beats as it dies.</summary>
            public void Bell(double at, double f, double gain, double decay)
            {
                for (int m = 0; m < BellModes.Length; m += 3)
                {
                    double g = gain * BellModes[m + 2] * .3, d = decay * BellModes[m + 1] * .5, hz = f * BellModes[m];
                    double off = R(.25, .8);
                    Mode(at, hz, d, g);
                    Mode(at, hz + off, d * .93, g * .7);
                }
            }

            /// <summary>Filtered noise with a level curve and a cutoff curve.</summary>
            public void Noise(double at, double dur, double[] amp, double[] cut, double q, int mode, double gain)
            {
                int start = S(at), len = S(dur);
                bool whole = loop && len >= n;
                float[] src = null;
                if (whole)
                {
                    // Circular: the same noise goes round twice and only the second, settled lap is kept.
                    len = n;
                    src = new float[n];
                    for (int i = 0; i < n; i++) src[i] = (float)White();
                }
                var f = new Svf();
                double level = gain * (mode == Band ? 1.6 : 1.2);
                for (int lap = whole ? 0 : 1; lap < 2; lap++)
                    for (int i = 0; i < len; i++)
                    {
                        if ((i & 31) == 0) f.Set(At(cut, i / (double)len), q);
                        f.Run(whole ? src[i] : White());
                        if (lap == 1) Put(start + i, (mode == Band ? f.Band : f.Low) * At(amp, i / (double)len) * level);
                    }
            }

            /// <summary>Scattered little knocks: gravel, splinters, chain, thorns. Density is a curve in grains per second.</summary>
            public void Grains(double at, double dur, double[] density, double lo, double hi, double shortest, double longest, double gain)
            {
                double t = 0;
                while (true)
                {
                    double rate = Math.Max(2, At(density, t / dur));
                    t += -Math.Log(R(1e-6, 1)) / rate;
                    if (t >= dur) return;
                    double fade = At(density, t / dur) <= 0 ? 0 : 1;
                    double f = lo * Math.Pow(hi / lo, R(0, 1)), d = R(shortest, longest), g = gain * fade * R(.15, 1) * R(.3, 1);
                    Mode(at + t, f, d, g);
                    Mode(at + t, f * R(1.4, 1.9), d * .6, g * .6);
                }
            }

            /// <summary>Stick-slip in a timber joint: a ragged train of clicks ringing the same three modes.</summary>
            public void Creak(double at, double dur, double[] rate, double body, double gain)
            {
                double t = 0;
                while (t < dur)
                {
                    double x = t / dur, g = gain * Math.Sin(Math.PI * Math.Min(1, x + .04)) * R(.45, 1);
                    Mode(at + t, body * R(.985, 1.015), .012, g);
                    Mode(at + t, body * 2.37, .008, g * .8);
                    Mode(at + t, body * 4.9, .004, g * .55);
                    t += R(.75, 1.3) / Math.Max(4, At(rate, x));
                }
            }

            /// <summary>
            /// A throat. A ragged glottal pulse (jitter, uneven cycles, growl) and breath, driven hard,
            /// then shaped by four formants that move as the jaw opens.
            /// </summary>
            public void Voice(double at, double dur, double[] pitch, double[] amp, double[] open, double[] formants,
                              double growl, double breath, double uneven, double gain)
            {
                int start = S(at), len = S(dur);
                var bank = new Svf[formants.Length];
                for (int k = 0; k < bank.Length; k++) bank[k] = new Svf();
                var chest = new Svf();
                var hide = new Svf();
                hide.Set(formants[1] * 1.7, .6);
                double[] level = { 1.2, .8, .4, .16 };
                double phase = 0, cycle = 1, target = 1, wobble = 0, slow = 0, flutter = 0;
                bool odd = false;
                double growlHz = R(24, 34), last = 0, hush = 0;
                for (int i = 0; i < len; i++)
                {
                    double x = i / (double)len;
                    wobble += (White() - wobble) * .004;
                    slow += (White() - slow) * .0004;
                    double f = At(pitch, x) * (1 + wobble * 1.1 + slow * 2.2);
                    if ((i & 31) == 0)
                    {
                        double jaw = At(open, x) * (1 + slow * 2);
                        for (int k = 0; k < bank.Length; k++) bank[k].Set(formants[k] * jaw, 3.2 + k);
                        chest.Set(Math.Max(140, f * 2.6), .8);
                    }
                    phase += f / Rate;
                    if (phase >= 1)
                    {
                        phase -= 1;
                        odd = !odd;
                        target = 1 - uneven * ((odd ? .45 : 0) + R(0, .45));                 // period doubling is what reads as "huge"
                    }
                    cycle += (target - cycle) * .02;
                    double pulse = phase < .62 ? Math.Sin(Math.PI * phase / .62) : -.55 * Math.Sin(Math.PI * (phase - .62) / .38);
                    pulse = pulse * Math.Abs(pulse) * 1.5;
                    flutter += 2 * Math.PI * growlHz * (1 + wobble * 6) / Rate;
                    double tremble = 1 - growl * .5 * (1 + Math.Sin(flutter));
                    hush += (White() - hush) * .3;
                    double air = hush * 1.7 * breath * (.25 + .75 * Math.Max(0, pulse));
                    double s = Math.Tanh((pulse * cycle + air) * tremble * 2.6);
                    double y = 0;
                    double lips = (s - .95 * last) * 7;                                      // radiation: lifts the voice out of the mud
                    last = s;
                    for (int k = 0; k < bank.Length; k++) { bank[k].Run(lips); y += bank[k].Band * level[k]; }
                    chest.Run(s);
                    hide.Run(y * 1.6 + chest.Low * .2);
                    y = Math.Tanh(hide.Low * 1.4);
                    Put(start + i, y * At(amp, x) * gain);
                }
            }

            /// <summary>A plucked gut string (Karplus-Strong). Tone 0 is dull, 1 is bright.</summary>
            public void Pluck(double at, double f, double tone, double gain, double decay)
            {
                double period = Rate / f - .5;
                int size = (int)period;
                double frac = period - size, tune = (1 - frac) / (1 + frac);
                var line = new double[size];
                double lp = 0, sum = 0;
                for (int i = 0; i < size; i++) { lp += (White() - lp) * (.15 + .6 * tone); line[i] = lp; sum += lp; }
                double peak = 1e-9;
                for (int i = 0; i < size; i++) { line[i] -= sum / size; peak = Math.Max(peak, Math.Abs(line[i])); }
                int start = S(at), len = S(decay * 2.2), soft = S(.002), fade = S(.08), p = 0;
                double keep = Math.Exp(-1.0 / (decay * .42 * f)), prev = 0, ax = 0, ay = 0, g = gain / peak * .8;
                for (int i = 0; i < len; i++)
                {
                    double o = line[p];
                    double avg = .5 * (o + prev) * keep;
                    prev = o;
                    double ap = tune * avg + ax - tune * ay;                                  // fractional delay
                    ax = avg; ay = ap;
                    line[p] = ap;
                    if (++p == size) p = 0;
                    double e = i < soft ? i / (double)soft : i > len - fade ? (len - i) / (double)fade : 1;
                    Put(start + i, o * g * e);
                }
            }

            /// <summary>A skin drum: falling body, two membrane modes, and the slap of the beater.</summary>
            public void Drum(double at, double f, double gain)
            {
                Thump(at, f * 2.1, f, .035, 13 / f, gain, 2);
                Mode(at, f * 2.3, 5.5 / f, gain * .3);
                Mode(at, f * 3.55, 3.5 / f, gain * .2);
                Noise(at, .06, SlapAmp, SlapCut, .8, Synth.Low, gain * .8);
            }

            static readonly double[] SlapAmp = { 0, 0, .06, 1, .3, .35, 1, 0 }, SlapCut = { 0, 2600, 1, 420 };

            /// <summary>Three detuned bowed voices with drifting colour. Bend is the fractional pitch change by the end.</summary>
            public void Strings(double at, double dur, double f, double[] amp, double gain, double bend = 0)
            {
                for (int v = 0; v < 3; v++)
                    Table(at, dur, f * (1 + (v - 1) * .0036 + R(-.0006, .0006)), amp, DarkString, BrightString,
                          .45, R(.11, .23), R(0, 1), .0035, gain * .5, bend, false);
            }

            /// <summary>Low horns: the louder they play, the brighter they blare.</summary>
            public void Brass(double at, double dur, double f, double[] amp, double blare, double gain)
            {
                for (int v = 0; v < 2; v++)
                    Table(at + v * .014, dur, f * (1 + (v - .5) * .005), amp, DarkBrass, BrightBrass, blare, 0, R(0, 1), .002, gain * .75, 0, true);
            }

            /// <summary>A soft hum of rune-light: pure tone, slow shimmer.</summary>
            public void Rune(double at, double dur, double f, double gain)
            {
                double[] env = { 0, 0, .3, 1, 1, 0 };
                Table(at, dur, f, env, Sine, DarkString, .3, 5.1, 0, .003, gain * .6, 0, false);
                Table(at, dur, f * 1.5 * 1.002, env, Sine, DarkString, .3, 4.3, .4, .003, gain * .35, 0, false);
                Table(at, dur, f * 3 * .999, env, Sine, Sine, 0, 0, 0, .004, gain * .15, 0, false);
            }

            void Table(double at, double dur, double f, double[] amp, float[] dark, float[] bright, double shine, double shineHz,
                       double shinePhase, double vibrato, double gain, double bend, bool follow)
            {
                int start = S(at), len = S(dur);
                double phase = R(0, 1) * TableSize, inc = f * TableSize / Rate, wob = 0, e = 0, mix = 0;
                double vib = R(0, 6.28), vibStep = 2 * Math.PI * R(4.1, 5.2) / Rate;
                for (int i = 0; i < len; i++)
                {
                    if ((i & 15) == 0)
                    {
                        double x = i / (double)len;
                        wob = 1 + vibrato * Math.Sin(vib + vibStep * i) * Math.Min(1, i / (double)Rate) + bend * x * x;
                        double lvl = At(amp, x);
                        mix = follow ? shine * lvl * lvl
                                     : shine * (shineHz > 0 ? .5 + .5 * Math.Sin(2 * Math.PI * (shineHz * i / Rate + shinePhase)) : 1);
                    }
                    e = At(amp, i / (double)len);
                    int p = (int)phase;
                    double fr = phase - p;
                    double d = dark[p] + (dark[p + 1] - dark[p]) * fr, b = bright[p] + (bright[p + 1] - bright[p]) * fr;
                    Put(start + i, (d + (b - d) * mix) * e * e * (3 - 2 * e) * gain);
                    phase += inc * wob;
                    if (phase >= TableSize) phase -= TableSize;
                }
            }

            /// <summary>An eight-line feedback delay network with damping. Loops are run twice so the tail wraps.</summary>
            public void Reverb(double wet, double seconds, double damp)
            {
                int[] size = { 1123, 1297, 1481, 1657, 1867, 2053, 2281, 2521 };
                var line = new float[8][];
                var pos = new int[8];
                var lp = new double[8];
                var back = new double[8];
                for (int k = 0; k < 8; k++)
                {
                    line[k] = new float[size[k]];
                    back[k] = Math.Pow(10, -3.0 * size[k] / (seconds * Rate));
                }
                double hp = 0;
                float[] dry = loop ? (float[])Buffer.Clone() : Buffer;
                for (int lap = loop ? 0 : 1; lap < 2; lap++)
                    for (int i = 0; i < n; i++)
                    {
                        double x = dry[i], sum = 0, y = 0;
                        hp += (x - hp) * .018;                                                // keep the deep lows dry and tight
                        double send = (x - hp * .7) * .35;
                        for (int k = 0; k < 8; k++)
                        {
                            double o = line[k][pos[k]];
                            lp[k] += (o - lp[k]) * (1 - damp);
                            double v = lp[k] * back[k];
                            sum += v;
                            y += (k & 1) == 0 ? o : -o;
                            back2[k] = v;
                        }
                        sum *= .25;                                                           // Householder mix
                        for (int k = 0; k < 8; k++)
                        {
                            line[k][pos[k]] = (float)(back2[k] - sum + send + 1e-18);
                            if (++pos[k] == size[k]) pos[k] = 0;
                        }
                        if (lap == 1) Buffer[i] = (float)(x + y * wet * 1.5);
                    }
            }

            readonly double[] back2 = new double[8];

            /// <summary>
            /// Trims the deep lows (a phone speaker cannot play them, and they would eat all the headroom),
            /// removes DC, presses the level up against the ceiling, and closes both ends of a one-shot.
            /// </summary>
            public Tape Finish(double peak, double drive, double lows = .35)
            {
                var shelf = new Svf();
                shelf.Set(170, .6);
                double x1 = 0, y1 = 0, r = 1 - 2 * Math.PI * 22 / Rate, top = 1e-9;
                float[] src = loop ? (float[])Buffer.Clone() : Buffer;
                for (int lap = loop ? 0 : 1; lap < 2; lap++)
                    for (int i = 0; i < n; i++)
                    {
                        shelf.Run(src[i]);
                        double x = src[i] - (1 - lows) * shelf.Low, y = x - x1 + r * y1;
                        x1 = x; y1 = y;
                        if (lap == 1) { Buffer[i] = (float)y; top = Math.Max(top, Math.Abs(y)); }
                    }
                double norm = peak / Math.Tanh(drive);
                int fin = loop ? 0 : S(.0015), fout = loop ? 0 : Math.Min(n / 3, S(.25));
                for (int i = 0; i < n; i++)
                {
                    double v = Math.Tanh(Buffer[i] / top * drive) * norm;
                    if (i < fin) v *= i / (double)fin;
                    if (i >= n - fout) { double k = (n - 1 - i) / (double)fout; v *= k * k * (3 - 2 * k); }
                    Buffer[i] = (float)v;
                }
                return this;
            }
        }

        /// <summary>State-variable filter, stable while its cutoff is being swept.</summary>
        sealed class Svf
        {
            double g, k, a1, s1, s2;
            public double Low, Band;

            public void Set(double hz, double q)
            {
                g = Math.Tan(Math.PI * Math.Min(hz, Rate * .45) / Rate);
                k = 1 / q;
                a1 = 1 / (1 + g * (g + k));
            }

            public void Run(double x)
            {
                double v3 = x - s2, v1 = a1 * (s1 + g * v3), v2 = s2 + g * v1;
                s1 = 2 * v1 - s1;
                s2 = 2 * v2 - s2;
                Low = v2;
                Band = v1 * k;
            }
        }

        const int TableSize = 2048;
        static readonly float[] Sine = Cycle(1, 1, 0, 0), DarkString = Cycle(14, 1.9, 0, 0), BrightString = Cycle(36, 1.05, 7, .8),
                                DarkBrass = Cycle(10, 2.1, 0, 0), BrightBrass = Cycle(34, .72, 9, 1.1);

        /// <summary>One band-limited cycle: partials falling as k^-slope with an optional bump, like a body resonance.</summary>
        static float[] Cycle(int partials, double slope, double bumpAt, double bump)
        {
            var t = new float[TableSize + 1];
            double rms = 0;
            for (int i = 0; i < TableSize; i++)
            {
                double y = 0;
                for (int k = 1; k <= partials; k++)
                {
                    double d = (k - bumpAt) / 3, taper = 1 - (k - 1) / (double)partials;
                    double a = Math.Pow(k, -slope) * (1 + (bump > 0 ? bump * Math.Exp(-d * d) : 0)) * (.3 + .7 * taper);
                    y += a * Math.Sin(2 * Math.PI * k * i / TableSize + k * k * .7);          // spread phases keep the crest low
                }
                t[i] = (float)y;
                rms += y * y;
            }
            rms = Math.Sqrt(rms / TableSize) * 1.8;
            for (int i = 0; i < TableSize; i++) t[i] /= (float)rms;
            t[TableSize] = t[0];
            return t;
        }
    }
}
