using System;
using UnityEngine;
using static Wealdfall.Sculpt;

namespace Wealdfall
{
    /// <summary>Smallest to largest.</summary>
    public enum WalkerKind { Rook, Palfrey, Steeple, Bastion, Wyrmkeel, Stavehall }

    /// <summary>One leg: where it joins the body, where the foot wants to rest, and its bone lengths.</summary>
    public struct LegSpec
    {
        public Vector3 Hip, Rest, Pole; public float Upper, Lower, Meta, Thick; public int Group;
        public LegSpec(Vector3 hip, Vector3 rest, Vector3 pole, float upper, float lower, float meta, float thick, int group)
        { Hip = hip; Rest = rest; Pole = pole; Upper = upper; Lower = lower; Meta = meta; Thick = thick; Group = group; }
    }

    public sealed class WalkerSpec
    {
        public string Name, Size, Blurb, Skill, SkillText; public int Cost, Slain; public float Clearance, Radius, Height, Speed, Turn, Hp, RamPoise;
        /// <summary>Where weapons bolt on, the first one at the prow. MountScale sizes the weapon; Ledges puts side mounts on outboard brackets.</summary>
        public Vector3[] Mounts; public float MountScale; public bool Ledges; public Vector3 Helm; public LegSpec[] Legs; public WheelSpec[] Wheels;
    }

    /// <summary>Every shape in the game. Pure geometry: returns Sculpts, never touches the engine.</summary>
    public static partial class Models
    {
        public static readonly Color Oak = new Color(.29f, .22f, .16f), DarkOak = new Color(.19f, .145f, .11f), PaleOak = new Color(.41f, .33f, .24f),
            Iron = new Color(.17f, .18f, .195f), Rust = new Color(.30f, .20f, .145f), Steel = new Color(.37f, .39f, .41f), Gold = new Color(.53f, .42f, .22f),
            Stone = new Color(.33f, .335f, .315f), DarkStone = new Color(.225f, .235f, .235f), Bone = new Color(.60f, .56f, .46f), MossC = new Color(.27f, .37f, .15f),
            Rune = new Color(.42f, .95f, .78f, 3), Ember = new Color(1f, .62f, .24f, 3), Baleful = new Color(1f, .30f, .16f, 3), Thatch = new Color(.44f, .36f, .20f), Slate = new Color(.115f, .12f, .135f), Horn = new Color(.215f, .18f, .14f);

        /// <summary>Which surface a palette colour is painted on.</summary>
        public static float Material(Color c, float other)
        {
            bool Is(Color q) => Math.Abs(q.r - c.r) < .002f && Math.Abs(q.g - c.g) < .002f && Math.Abs(q.b - c.b) < .002f;
            if (Is(Oak) || Is(DarkOak) || Is(PaleOak) || Is(Horn) || Is(Char) || Is(Timber) || Is(TimberGrey) || Is(TimberDark) || Is(Fresh) || Is(Shingle) || Is(ShingleOld)) return Wood;
            if (Is(Stone) || Is(DarkStone) || Is(Slate) || Is(Plaster)) return Rock;
            if (Is(Iron) || Is(Rust) || Is(Steel) || Is(Gold)) return Metal;
            return Is(Bone) ? Rock : other;
        }

        /// <summary>Heraldic field colours a warden can carry.</summary>
        public static readonly Color[] Heraldry =
        {
            new Color(.40f, .085f, .075f), new Color(.12f, .18f, .29f), new Color(.46f, .34f, .14f), new Color(.13f, .23f, .16f), new Color(.24f, .13f, .24f), new Color(.52f, .49f, .43f),
        };

        // ================================================================ walkers
        static void Railing(Sculpt s, float w, float z0, float z1, float y, Color shield, int posts)
        {
            for (int side = -1; side <= 1; side += 2)
            {
                for (int i = 0; i <= posts; i++)
                {
                    float z = Mathf.Lerp(z0, z1, i / (float)posts);
                    s.Box(V3(side * w, y + .45f, z), V3(.13f, .95f, .13f), DarkOak);
                    if (i < posts) // heater shields hung over the rail
                    {
                        float zz = Mathf.Lerp(z0, z1, (i + .5f) / posts), x = side * (w + .12f);
                        Color c = (i & 1) == 0 ? shield : Bone;
                        s.Sheet(V3(x, y + .85f, zz - .36f), V3(x, y + .85f, zz + .36f), V3(x + side * .04f, y + .2f, zz + .3f), V3(x + side * .04f, y + .2f, zz - .3f), c);
                        s.Sheet(V3(x + side * .04f, y + .2f, zz - .3f), V3(x + side * .04f, y + .2f, zz + .3f), V3(x, y - .2f, zz), V3(x, y - .2f, zz), c);
                        s.Box(V3(x + side * .05f, y + .48f, zz), V3(.12f, .2f, .2f), Iron);
                    }
                }
                s.Beam(V3(side * w, y + .95f, z0), V3(side * w, y + .95f, z1), .16f, .12f, Oak);
            }
        }
        static void Lantern(Sculpt s, Vector3 p)
        {
            s.Box(p, V3(.26f, .36f, .26f), Glow(Ember)); s.Spire(p + V3(0, .18f, 0), .24f, .26f, Iron, 1); s.Box(p - V3(0, .22f, 0), V3(.34f, .08f, .34f), Iron);
        }
        public static Sculpt Bolt()
        {
            var s = new Sculpt(3);
            s.Rod(V3(0, 0, -1.3f), V3(0, 0, .9f), .06f, .06f, 5, PaleOak); s.Rod(V3(0, 0, .8f), V3(0, 0, 1.6f), .16f, .01f, 4, Glow(Rune));
            for (int i = 0; i < 3; i++) { var q = Quaternion.Euler(0, 0, i * 120); s.Sheet(V3(0, 0, -1.3f), q * V3(0, .28f, -1.4f), q * V3(0, .2f, -.8f), V3(0, 0, -.6f), Glow(Rune, .6f)); }
            return s;
        }

        // ================================================================ people
        /// <summary>Body parts for knights, wights and pilgrims. Each is modelled around its own joint.</summary>
        public static Sculpt Person(string part, int look, Color cloth)
        {
            // look: 0 warden (player), 1 barrow-wight, 2 pilgrim
            var s = new Sculpt(20 + look);
            Color plate = look == 1 ? Rust : look == 2 ? Oak : Steel, dark = look == 1 ? new Color(.17f, .17f, .16f) : new Color(.19f, .17f, .16f);
            switch (part)
            {
                case "torso": // origin at the waist
                    s.Tube(new[] { V3(0, -.1f, 0), V3(0, .15f, 0), V3(0, .45f, .02f), V3(0, .62f, 0) }, new[] { .2f, .19f, .25f, .13f }, 8, dark, plate, .03f, 1.25f);
                    s.Tube(new[] { V3(0, .06f, 0), V3(0, -.42f, 0) }, new[] { .23f, .33f }, 8, cloth, cloth, .06f, 1.1f);
                    s.Box(V3(0, .05f, 0), V3(.5f, .09f, .4f), DarkOak);
                    for (int d = -1; d <= 1; d += 2) s.Blob(V3(d * .33f, .52f, 0), V3(.16f, .13f, .17f), plate, plate, 4, 7, .05f);
                    if (look != 1) s.Sheet(V3(-.2f, .58f, .22f), V3(.2f, .58f, .22f), V3(.2f, -.4f, .33f), V3(-.2f, -.4f, .33f), cloth);
                    break;
                case "cloak":
                    for (int i = 0; i < 5; i++)
                    {
                        float a = -.3f + i * .12f, b = a + .12f, tear = look == 1 ? s.R(0, .35f) : 0;
                        s.Sheet(V3(a * .8f, 0, -.02f), V3(b * .8f, 0, -.02f), V3(b * 1.35f, -1.1f + tear, -.18f), V3(a * 1.35f, -1.1f + tear * .6f, -.18f), cloth);
                    }
                    break;
                case "head":
                    if (look == 2) { s.Blob(V3(0, .16f, .02f), V3(.12f, .16f, .13f), Bone, Bone, 5, 7, .03f); s.Tube(new[] { V3(0, .05f, -.03f), V3(0, .22f, -.04f), V3(0, .4f, -.1f) }, new[] { .19f, .18f, .02f }, 7, cloth, cloth, .04f); }
                    else
                    {
                        s.Tube(new[] { V3(0, 0, 0), V3(0, .16f, .01f), V3(0, .3f, 0), V3(0, .38f, 0) }, new[] { .15f, .16f, .14f, .03f }, 8, plate, plate, .02f);
                        s.Box(V3(0, .19f, .15f), V3(.2f, .03f, .05f), look == 1 ? Glow(Baleful) : Glow(Rune, .55f)); s.Box(V3(0, .13f, .155f), V3(.03f, .22f, .05f), look == 1 ? Rust : Gold);
                        if (look == 0) for (int i = 0; i < 4; i++) s.Box(V3(0, .42f + i * .03f, .04f - i * .08f), V3(.05f, .16f, .1f), cloth);
                        else for (int d = -1; d <= 1; d += 2) s.Tube(new[] { V3(d * .12f, .3f, 0), V3(d * .27f, .42f, 0), V3(d * .28f, .6f, .03f) }, new[] { .045f, .035f, .005f }, 5, Bone, Bone);
                    }
                    break;
                case "upperarm": s.Tube(new[] { V3(0, .02f, 0), V3(0, -.3f, 0) }, new[] { .085f, .07f }, 6, dark, dark); break;
                case "forearm": s.Tube(new[] { V3(0, 0, 0), V3(0, -.12f, 0), V3(0, -.27f, 0) }, new[] { .085f, .09f, .06f }, 6, plate, plate); s.Blob(V3(0, -.32f, .01f), V3(.06f, .07f, .06f), dark, dark, 4, 6, 0); break;
                case "thigh": s.Tube(new[] { V3(0, .05f, 0), V3(0, -.42f, 0) }, new[] { .12f, .09f }, 6, dark, dark); break;
                case "shin": s.Tube(new[] { V3(0, .04f, .02f), V3(0, -.15f, .01f), V3(0, -.42f, 0) }, new[] { .1f, .095f, .065f }, 6, plate, plate); s.Box(V3(0, -.45f, .06f), V3(.13f, .1f, .3f), plate); break;
                case "sword":
                    s.Rod(V3(0, 0, -.16f), V3(0, 0, .1f), .025f, .025f, 5, DarkOak); s.Box(V3(0, 0, .12f), V3(.32f, .05f, .05f), look == 1 ? Rust : Gold); s.Blob(V3(0, 0, -.19f), V3(.045f, .045f, .045f), Gold, Gold, 4, 6, 0);
                    s.Box(V3(0, 0, .68f), V3(.085f, .022f, 1.08f), look == 1 ? Rust : Steel); s.Rod(V3(0, 0, 1.2f), V3(0, 0, 1.42f), .04f, .001f, 4, look == 1 ? Rust : Steel);
                    if (look == 0) s.Box(V3(0, 0, .62f), V3(.022f, .03f, .7f), Glow(Rune));
                    break;
                case "shield":
                    s.Sheet(V3(-.3f, .38f, 0), V3(.3f, .38f, 0), V3(.28f, -.08f, .04f), V3(-.28f, -.08f, .04f), cloth); s.Sheet(V3(-.28f, -.08f, .04f), V3(.28f, -.08f, .04f), V3(0, -.5f, .02f), V3(0, -.5f, .02f), cloth);
                    s.Box(V3(0, .02f, .05f), V3(.07f, .74f, .03f), look == 1 ? Rust : Bone); s.Box(V3(0, .16f, .05f), V3(.5f, .07f, .03f), look == 1 ? Rust : Bone); s.Blob(V3(0, .16f, .07f), V3(.09f, .09f, .06f), Iron, Iron, 4, 7, 0);
                    break;
                case "staff": s.Tube(new[] { V3(0, 0, -.9f), V3(.02f, 0, 0), V3(0, .02f, .9f) }, new[] { .03f, .035f, .03f }, 5, Oak, Oak, .1f); s.At(V3(0, 0, 1.1f), Quaternion.Euler(90, 0, 0)); Lantern(s, Vector3.zero); break;
            }
            return s;
        }

        // ================================================================ scenery
        public static Sculpt Tree(int variant)
        {
            var s = new Sculpt(100 + variant); s.Jitter = .1f; s.Default = Earth;
            if (variant < 4) // wide old oaks
            {
                float h = s.R(4.5f, 7f), lean = s.R(-.7f, .7f);
                s.Tube(new[] { V3(0, -.6f, 0), V3(0, .6f, 0), V3(lean * .4f, h * .55f, 0), V3(lean, h, .2f) }, new[] { 1.1f, .7f, .52f, .36f }, 7, DarkOak, Oak, .12f);
                Color lo = new Color(.10f, .16f, .09f), hi = variant == 3 ? new Color(.38f, .31f, .14f) : new Color(.25f, .33f, .15f);
                for (int i = 0; i < 7; i++)
                {
                    float a = i * .95f + s.R(-.3f, .3f), r = i == 0 ? 0 : s.R(1.9f, 3.4f); var c = V3(lean + (float)Math.Cos(a) * r, h + s.R(-.2f, 1.7f) + (i == 0 ? 1.8f : 0), (float)Math.Sin(a) * r);
                    var elbow = V3(lean * .7f + (float)Math.Cos(a + .5f) * r * .5f, h * .82f, (float)Math.Sin(a + .5f) * r * .5f);
                    s.Tube(new[] { V3(lean * .6f, h * (.5f + (i % 3) * .1f), .1f), elbow, c }, new[] { .27f, .17f, .05f }, 5, DarkOak, DarkOak, .12f);
                    float k = s.R(1.5f, 2.4f); s.Blob(c, V3(k * .95f, k * .6f, k * .9f), lo, lo, 4, 7, .22f); Canopy(s, c, V3(k * 1.35f, k * .9f, k * 1.3f), 62, .62f, lo, hi);
                }
            }
            else if (variant < 6) // dark spruces
            {
                float h = s.R(11, 16); s.Rod(V3(0, -.5f, 0), V3(0, h * .9f, 0), .42f, .08f, 6, DarkOak);
                for (int i = 0; i < 6; i++) { float t = i / 6f, r = (1 - t) * 2.9f + .3f; s.Tube(new[] { V3(0, h * (.18f + t * .7f), 0), V3(0, h * (.18f + t * .7f) + 2.9f, 0) }, new[] { r, .03f }, 8, new Color(.07f, .12f, .09f), new Color(.12f, .19f, .12f), .22f); }
                for (int k = 0; k < 26; k++) { float t = s.R(0, .92f), r = (1 - t) * 3.1f + .3f, a = s.R(0, 6.28f), y = h * (.17f + t * .8f); var o = V3((float)Math.Cos(a), 0, (float)Math.Sin(a)); var q = V3(-o.z, 0, o.x); s.Leaf(o * (r * .3f) + V3(0, y + 1, 0) + q * .45f, o * (r * .3f) + V3(0, y + 1, 0) - q * .45f, o * (r * 1.12f) + V3(0, y - .5f, 0), o + V3(0, .7f, 0), new Color(.12f, .19f, .12f)); }
            }
            else // dead gallows-wood
            {
                float h = s.R(6, 8);
                s.Tube(new[] { V3(0, -.5f, 0), V3(.3f, h * .4f, 0), V3(-.2f, h * .75f, .3f), V3(.2f, h, 0) }, new[] { .75f, .45f, .28f, .05f }, 6, new Color(.17f, .155f, .145f), new Color(.23f, .215f, .2f), .14f);
                for (int i = 0; i < 7; i++) { float a = i * 2.4f, y = h * (.45f + i * .07f); var b = V3((float)Math.Cos(a) * 1.7f, y + 1.1f, (float)Math.Sin(a) * 1.7f); s.Tube(new[] { V3(0, y, 0), b, b + V3((float)Math.Cos(a) * .9f, .9f, (float)Math.Sin(a) * .9f) }, new[] { .2f, .1f, .01f }, 4, new Color(.17f, .155f, .145f), new Color(.23f, .215f, .2f)); }
            }
            return s;
        }
        static void Canopy(Sculpt s, Vector3 c, Vector3 r, int leaves, float size, Color lo, Color hi)
        {
            for (int i = 0; i < leaves; i++)
            {
                double p = Math.Acos(1 - 1.7 * s.R(0, 1)), a = s.R(0, 6.283f); var d = V3((float)(Math.Sin(p) * Math.Cos(a)), (float)Math.Cos(p), (float)(Math.Sin(p) * Math.Sin(a)));
                var q = c + V3(d.x * r.x, d.y * r.y, d.z * r.z) * s.R(.68f, 1.02f); Vector3 u() => V3(s.R(-1, 1), s.R(-.8f, .8f), s.R(-1, 1)) * size;
                s.Leaf(q + u(), q + u(), q + u(), d + V3(0, .35f, 0), Color.Lerp(lo, hi, Mathf.Clamp01(d.y * .6f + .35f)));
            }
        }
        /// <summary>What the long war left behind: 0 ribcage of a dead giant, 1 stakes and torn banners, 2 gibbet, 3 brazier, 4 broken siege wheel and bones.</summary>
        public static Sculpt Grim(int kind, int seed)
        {
            var s = new Sculpt(800 + seed); s.Jitter = .1f; var tat = new Color(.15f, .07f, .065f);
            if (kind == 0)
            {
                s.Tube(new[] { V3(0, 1.2f, -17), V3(0, 2.4f, -8), V3(0, 2.6f, 2), V3(0, 1.4f, 11) }, new[] { .5f, 1f, 1.1f, .7f }, 7, Bone, Bone, .16f);
                for (int i = 0; i < 9; i++) for (int d = -1; d <= 1; d += 2)
                {
                    if ((i * 7 + d + seed) % 6 == 0) continue; float z = -9 + i * 2.3f, k = (float)Math.Sin((i + 1.4) / 10.5 * Math.PI), h = 6 + 8 * k, w = 4 + 3.2f * k;
                    s.Tube(new[] { V3(0, 2.2f, z), V3(d * w * .8f, 3.2f, z), V3(d * w * 1.15f, h * .55f, z - .4f), V3(d * w * .85f, h * .9f, z - .9f), V3(d * w * .25f, h * 1.05f, z - 1.4f) }, new[] { .55f, .5f, .42f, .3f, .05f }, 6, Bone, Bone, .1f);
                }
                s.Blob(V3(1.5f, 1.4f, 16), V3(2.4f, 2.1f, 4), Bone, Bone, 6, 9, .12f); s.Box(V3(2.9f, 2.1f, 16.6f), V3(1.5f, 1f, 1.5f), new Color(.03f, .03f, .03f)); for (int i = 0; i < 6; i++) s.Rod(V3(.4f + i * .45f, .8f, 19.4f - Math.Abs(i - 2.5f) * .4f), V3(.4f + i * .45f, -.4f, 19.8f), .26f, .02f, 5, Bone);
                s.Smooth(.3f).Moss(MossC, .35f);
            }
            else if (kind == 1)
            {
                for (int i = 0; i < 13; i++) { float x = -9 + i * 1.5f + s.R(-.3f, .3f); s.Rod(V3(x, -.4f, 0), V3(x + s.R(-.3f, .3f), s.R(1.9f, 3f), 1.7f), .13f, .01f, 5, DarkOak); }
                for (int i = 0; i < 4; i++) { float x = -7.5f + i * 5 + s.R(-1, 1), h = s.R(5, 7.5f), w = .8f; s.Rod(V3(x, -.4f, -1), V3(x + s.R(-.7f, .7f), h, -1.2f), .1f, .06f, 5, DarkOak); s.Beam(V3(x - w, h - .3f, -1.2f), V3(x + w, h - .3f, -1.2f), .09f, .09f, DarkOak); for (int k = 0; k < 4; k++) s.Sheet(V3(x - w + k * .4f, h - .35f, -1.15f), V3(x - w + k * .4f + .38f, h - .35f, -1.15f), V3(x - w + k * .4f + .3f, h - s.R(1.7f, 3.8f), -.9f), V3(x - w + k * .4f + .1f, h - s.R(1.9f, 3.4f), -.9f), tat); }
            }
            else if (kind == 2)
            {
                s.Beam(V3(0, -.5f, 0), V3(0, 7.5f, 0), .38f, .38f, DarkOak); s.Beam(V3(-.3f, 7.3f, 0), V3(3.4f, 7.3f, 0), .3f, .3f, DarkOak); s.Beam(V3(0, 5.6f, 0), V3(1.7f, 7.2f, 0), .2f, .2f, DarkOak); s.Rod(V3(3f, 7.2f, 0), V3(3f, 5.6f, 0), .04f, .04f, 4, Iron);
                for (int i = 0; i < 8; i++) { double a = Math.PI * i / 4; var o = V3((float)Math.Cos(a), 0, (float)Math.Sin(a)); s.Tube(new[] { V3(3, 5.6f, 0), V3(3, 5, 0) + o * .55f, V3(3, 3.6f, 0) + o * .6f, V3(3, 2.9f, 0) }, new[] { .04f, .045f, .045f, .04f }, 4, Iron, Iron); }
                s.Tube(new[] { V3(3, 3.2f, 0), V3(3.1f, 3.9f, .1f), V3(3f, 4.5f, 0) }, new[] { .3f, .2f, .26f }, 6, tat, tat, .1f); s.Blob(V3(3.05f, 4.75f, .12f), V3(.18f, .22f, .2f), Bone, Bone, 5, 7, .05f);
            }
            else if (kind == 3)
            {
                for (int i = 0; i < 3; i++) { double a = i * 2.09; s.Rod(V3((float)Math.Cos(a) * .85f, 0, (float)Math.Sin(a) * .85f), V3((float)Math.Cos(a) * .35f, 1.8f, (float)Math.Sin(a) * .35f), .07f, .06f, 4, Iron); }
                s.Tube(new[] { V3(0, 1.5f, 0), V3(0, 1.75f, 0), V3(0, 2.15f, 0) }, new[] { .3f, .6f, .8f }, 9, Iron, Iron); for (int i = 0; i < 9; i++) { double a = i * .7; float r = i % 3 * .22f; s.Rod(V3((float)Math.Cos(a) * r, 2f, (float)Math.Sin(a) * r), V3((float)Math.Cos(a) * r * .5f, 2.7f + (i % 4) * .28f, (float)Math.Sin(a) * r * .5f), .2f, .01f, 4, Glow(Ember)); }
            }
            else
            {
                for (int i = 0; i < 12; i++) { double a = Math.PI * i / 6, b = Math.PI * (i + 1) / 6; if (i > 8) continue; s.Beam(V3((float)Math.Cos(a) * 2.6f, 1.6f + (float)Math.Sin(a) * 2.6f, 0), V3((float)Math.Cos(b) * 2.6f, 1.6f + (float)Math.Sin(b) * 2.6f, 0), .4f, .5f, DarkOak); if (i % 2 == 0) s.Beam(V3(0, 1.6f, 0), V3((float)Math.Cos(a) * 2.5f, 1.6f + (float)Math.Sin(a) * 2.5f, 0), .2f, .2f, Oak); }
                for (int i = 0; i < 9; i++) { var c = V3(s.R(-3.5f, 3.5f), .18f, s.R(.8f, 3.5f)); s.Blob(c, V3(.2f, .22f, .25f), Bone, Bone, 5, 7, .06f); s.Rod(c + V3(.4f, -.05f, 0), c + V3(1.1f, -.02f, s.R(-.6f, .6f)), .06f, .05f, 5, Bone); }
                for (int i = 0; i < 4; i++) s.Rod(V3(s.R(-3, 3), -.1f, s.R(-1, 2)), V3(s.R(-3, 3), 2.3f, s.R(-1, 2)), .035f, .03f, 4, PaleOak);
            }
            return s;
        }
        public static Sculpt Boulder(int v)
        {
            var s = new Sculpt(200 + v); s.Blob(V3(0, .3f, 0), V3(s.R(1f, 2f), s.R(.8f, 1.5f), s.R(1f, 2f)), DarkStone, Stone, 5, 7, .22f); return s.Smooth(.72f).Moss(MossC, .5f);
        }
        /// <summary>Things a warden gathers: 0 timber, 1 iron, 2 relic-bloom.</summary>
        public static Sculpt Resource(int kind)
        {
            var s = new Sculpt(300 + kind);
            if (kind == 0) for (int i = 0; i < 5; i++) { float x = (i % 3 - 1) * .8f + (i > 2 ? .4f : 0), y = i > 2 ? 1.05f : .4f; s.Rod(V3(x, y, -1.8f), V3(x, y, 1.8f), .42f, .42f, 8, Oak); s.Rod(V3(x, y, 1.79f), V3(x, y, 1.84f), .34f, .3f, 8, PaleOak); s.Rod(V3(x, y, -1.79f), V3(x, y, -1.84f), .34f, .3f, 8, PaleOak); }
            else if (kind == 1) { s.Blob(V3(0, .5f, 0), V3(1.5f, 1.1f, 1.3f), DarkStone, Stone, 5, 7, .2f); for (int i = 0; i < 6; i++) { float a = i * 1.05f; s.Rod(V3((float)Math.Cos(a) * .7f, .8f, (float)Math.Sin(a) * .6f), V3((float)Math.Cos(a) * 1.4f, 1.9f + (i % 2) * .5f, (float)Math.Sin(a) * 1.2f), .26f, .02f, 5, new Color(.62f, .50f, .42f, .12f)); } }
            else for (int i = 0; i < 7; i++) { float a = i * .9f, r = .3f + (i % 3) * .35f; var p = V3((float)Math.Cos(a) * r, 1 + (i % 2) * .45f, (float)Math.Sin(a) * r); s.Rod(V3(p.x * .5f, 0, p.z * .5f), p, .04f, .03f, 4, new Color(.2f, .34f, .16f)); s.Blob(p, V3(.2f, .26f, .2f), Glow(Rune), Glow(Bone, .8f), 4, 6, .1f); }
            return s;
        }
        public static Sculpt Shrine()
        {
            var s = new Sculpt(400);
            for (int i = 0; i < 3; i++) s.Tube(new[] { V3(0, i * .28f - .1f, 0), V3(0, i * .28f + .2f, 0) }, new[] { 2.8f - i * .6f, 2.7f - i * .6f }, 10, Stone, Stone, .04f);
            for (int d = -1; d <= 1; d += 2) s.Tube(new[] { V3(d * 1.15f, .7f, 0), V3(d * 1.2f, 3.2f, 0), V3(d * .8f, 4.6f, 0), V3(0, 5.5f, 0) }, new[] { .32f, .26f, .24f, .2f }, 6, Stone, DarkStone, .06f);
            s.Moss(MossC, .45f); s.Tube(new[] { V3(0, 4.7f, 0), V3(0, 4.3f, 0), V3(0, 3.7f, 0), V3(0, 3.4f, 0) }, new[] { .1f, .34f, .42f, .6f }, 9, Gold, Gold);
            for (int i = 0; i < 9; i++) { float a = i * .7f; s.Rod(V3((float)Math.Cos(a) * 1.3f, .7f, (float)Math.Sin(a) * 1.2f), V3((float)Math.Cos(a) * 1.3f, .95f + (i % 3) * .12f, (float)Math.Sin(a) * 1.2f), .09f, .08f, 5, Bone); s.Blob(V3((float)Math.Cos(a) * 1.3f, 1.12f + (i % 3) * .12f, (float)Math.Sin(a) * 1.2f), V3(.06f, .13f, .06f), Glow(Ember), Glow(Ember), 4, 5, 0); }
            return s;
        }
        static void Arch(Sculpt s, Vector3 o, float yaw, float w, float h, float t, Color c)
        {
            var q = Quaternion.Euler(0, yaw, 0);
            for (int d = -1; d <= 1; d += 2)
            {
                s.Beam(o + q * V3(d * w / 2, -1, 0), o + q * V3(d * w / 2, h * .6f, 0), t, t, c);
                s.Beam(o + q * V3(d * w / 2, h * .6f, 0), o + q * V3(d * w * .36f, h * .85f, 0), t * .9f, t, c); s.Beam(o + q * V3(d * w * .36f, h * .85f, 0), o + q * V3(0, h * 1.05f, 0), t * .9f, t, c);
            }
        }
        /// <summary>Ruins: 0 abbey nave, 1 broken tower, 2 curtain wall, 3 standing stones, 4 barrow, 5 aqueduct span.</summary>
        public static Sculpt Ruin(int kind, int seed)
        {
            var s = new Sculpt(500 + seed); s.Jitter = .1f; s.Default = Earth;
            if (kind == 0)
            {
                for (int i = 0; i < 5; i++)
                {
                    Arch(s, V3(0, 0, -20 + i * 10), 0, 14, 19, 1.6f, Stone);
                    for (int d = -1; d <= 1; d += 2)
                    {
                        if ((i + d) % 3 != 0) { s.Box(V3(d * 7, 3, -15 + i * 10), V3(1.1f, 6 + s.R(-3, 3), 9), Stone); }
                        s.Beam(V3(d * 7, 10, -20 + i * 10), V3(d * 12, 0, -20 + i * 10), 1.1f, 1.3f, DarkStone); // flying buttress
                    }
                }
                s.Box(V3(0, 6, 25), V3(5, 14, 1.6f), DarkStone); for (int d = -1; d <= 1; d += 2) { s.Box(V3(d * 7, 12, 25), V3(5, 28 - (d + 1) * 5, 5), Stone); if (d < 0) s.Spire(V3(-7, 26, 25), 3, 13, Slate, 5); }
                for (int i = 0; i < 16; i++) { double a = Math.PI * i / 8; s.Beam(V3(0, 13.5f, 24), V3((float)Math.Cos(a) * 3.4f, 13.5f + (float)Math.Sin(a) * 3.4f, 24), .25f, .25f, i % 2 == 0 ? Glow(new Color(.95f, .75f, .4f), .55f) : DarkStone); }
            }
            else if (kind == 1)
            {
                for (int y = 0; y < 9; y++) for (int i = 0; i < 12; i++)
                {
                    if (y > 4 && s.R(0, 9) < (y - 4) * 1.9f + (i < 6 ? 2 : -2)) continue;
                    double a = Math.PI * 2 * (i + (y & 1) * .5) / 12; s.Box(V3((float)Math.Cos(a) * 4, y * 1.7f, (float)Math.Sin(a) * 4), V3(2.1f, 1.68f, 1.1f), Quaternion.Euler(0, (float)(90 - a * 180 / Math.PI), 0), y % 4 == 3 ? DarkStone : Stone);
                }
            }
            else if (kind == 2)
            {
                for (int i = 0; i < 7; i++) { float h = 5.5f + s.R(-3.4f, 1); s.Box(V3(-12 + i * 4, h / 2 - .6f, s.R(-.15f, .15f)), V3(3.95f, h + 1.2f, 1.7f), Stone); if (h > 5) for (int d = -1; d <= 1; d += 2) s.Box(V3(-12 + i * 4 + d, h + .5f, 0), V3(1.1f, 1.1f, 1.7f), Stone); }
                for (int i = 0; i < 6; i++) s.Box(V3(s.R(-13, 13), .2f, s.R(2, 5)), V3(1.2f, .9f, 1), Quaternion.Euler(s.R(-30, 30), s.R(0, 90), 10), Stone);
            }
            else if (kind == 3)
            {
                for (int i = 0; i < 9; i++) { double a = Math.PI * 2 * i / 9; float h = s.R(3.5f, 6.5f); s.Box(V3((float)Math.Cos(a) * 9, h / 2 - .5f, (float)Math.Sin(a) * 9), V3(1.8f, h + 1, .9f), Quaternion.Euler(s.R(-9, 9), (float)(90 - a * 180 / Math.PI), s.R(-8, 8)), DarkStone, .75f); if (i % 3 == 0) s.Box(V3((float)Math.Cos(a) * 8.5f, h * .5f, (float)Math.Sin(a) * 8.5f), V3(.12f, .8f, .12f), Glow(Rune, .8f)); }
            }
            else if (kind == 4)
            {
                s.Blob(V3(0, -1, 0), V3(9, 5.4f, 12), new Color(.20f, .31f, .13f), new Color(.34f, .43f, .18f), 6, 12, .06f);
                for (int d = -1; d <= 1; d += 2) s.Box(V3(d * 1.8f, 1.2f, 11), V3(1.2f, 4.4f, 2.2f), DarkStone); s.Box(V3(0, 3.7f, 11), V3(5.6f, 1.1f, 2.6f), Stone); s.Box(V3(0, 1.2f, 10.6f), V3(2.6f, 4, .4f), new Color(.04f, .05f, .05f));
            }
            else { Arch(s, V3(0, 0, 0), 0, 26, 42, 5, DarkStone); s.Box(V3(0, 47, 0), V3(34, 5, 6), DarkStone); }
            return s.Moss(MossC, kind == 4 ? 0 : .42f);
        }
        /// <summary>Market tent for the caravan camps.</summary>
        public static Sculpt Tent(Color cloth, int seed)
        {
            var s = new Sculpt(600 + seed); const int n = 8;
            for (int i = 0; i < n; i++)
            {
                double a = Math.PI * 2 * i / n, b = Math.PI * 2 * (i + 1) / n; Color c = i % 2 == 0 ? cloth : Bone;
                Vector3 p(double t, float r, float y) => V3((float)Math.Cos(t) * r, y, (float)Math.Sin(t) * r);
                s.Sheet(p(a, 2.7f, 2.3f), p(b, 2.7f, 2.3f), V3(0, 4.7f, 0), V3(0, 4.7f, 0), c); if (i != 1 && i != 2) s.Sheet(p(a, 2.7f, 2.3f), p(b, 2.7f, 2.3f), p(b, 2.9f, 0), p(a, 2.9f, 0), c);
            }
            Standard(s, V3(0, 0, 0), 6.2f, .5f, 1.6f, cloth); return s;
        }
        public static Sculpt Grave() { var s = new Sculpt(700); s.Box(V3(0, .6f, 0), V3(.8f, 1.3f, .2f), Quaternion.Euler(4, 0, 5), Stone, .9f); s.Beam(V3(.25f, -.1f, .35f), V3(.05f, 1.3f, .25f), .06f, .06f, Steel); s.Blob(V3(0, .25f, .4f), V3(.16f, .22f, .16f), Glow(Ember), Glow(Ember), 4, 6, .1f); return s; }
    }
}
