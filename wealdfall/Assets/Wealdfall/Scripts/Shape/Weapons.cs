using System;
using UnityEngine;
using static Wealdfall.Sculpt;

namespace Wealdfall
{
    /// <summary>What a warden can build and bolt to a walker's mounts. None leaves the iron ring bare.</summary>
    public enum WeaponKind { None, Ballista, Mangonel, Cinderspout, Gravehook, Runelamp }

    public sealed class WeaponSpec
    {
        public string Name, Blurb;
        /// <summary>Cost to build, in what Models.Resource gives.</summary>
        public int Timber, Iron, Bloom;
        /// <summary>Damage and stagger per shot (per tick for streams), seconds between shots, flight speed and reach. Bigger walkers multiply damage by their mount size.</summary>
        public float Damage, Poise, Delay, Speed, Range, Drop, Blast;
        /// <summary>Where the shot leaves, from the pivot, at mount scale 1; and the pivot's height above the ring.</summary>
        public float Muzzle, Pivot;
    }

    public static partial class Models
    {
        public static readonly WeaponSpec[] Weapons =
        {
            new WeaponSpec { Name = "Empty mount", Blurb = "An iron ring, waiting." },
            new WeaponSpec { Name = "Ballista", Blurb = "Fast, straight and dependable. Aim for the head.", Timber = 3, Iron = 1, Damage = 46, Poise = 10, Delay = .95f, Speed = 95, Range = 190, Muzzle = 2, Pivot = .95f },
            new WeaponSpec { Name = "Mangonel", Blurb = "Lobs a gravestone. Slow, but it staggers giants and flattens camps.", Timber = 6, Iron = 2, Damage = 120, Poise = 34, Delay = 3.2f, Speed = 46, Range = 150, Drop = 14, Blast = 7, Muzzle = .6f, Pivot = 1.1f },
            new WeaponSpec { Name = "Cinderspout", Blurb = "An iron maw that pours ember at close range.", Timber = 2, Iron = 5, Bloom = 1, Damage = 13, Poise = 1.6f, Delay = .16f, Speed = 34, Range = 30, Muzzle = 1.7f, Pivot = .95f },
            new WeaponSpec { Name = "Gravehook", Blurb = "A barbed harpoon on a chain. Slows whatever it bites.", Timber = 4, Iron = 5, Damage = 64, Poise = 20, Delay = 2.4f, Speed = 72, Range = 80, Muzzle = 2, Pivot = .95f },
            new WeaponSpec { Name = "Runelamp", Blurb = "Bends light into a seeking shard. Never misses, never hurries.", Timber = 2, Iron = 3, Bloom = 3, Damage = 58, Poise = 6, Delay = 1.5f, Speed = 42, Range = 130, Muzzle = .8f, Pivot = 1.35f },
        };

        /// <summary>What a weapon throws.</summary>
        public static Sculpt Shot(WeaponKind kind)
        {
            if (kind == WeaponKind.Mangonel) return new Sculpt(50).Box(V3(0, 0, 0), V3(.8f, 1.1f, .4f), Quaternion.identity, Stone, .8f);
            if (kind == WeaponKind.Runelamp) return new Sculpt(51).Rod(V3(0, 0, 0), V3(0, 0, .8f), .2f, .01f, 5, Glow(Rune)).Rod(V3(0, 0, 0), V3(0, 0, -.6f), .2f, .01f, 5, Glow(Rune, .7f));
            return Bolt();
        }

        /// <summary>The fixed stand that sits in the ring.</summary>
        public static Sculpt WeaponBase(WeaponKind kind)
        {
            var s = new Sculpt(30 + (int)kind); float h = Weapons[(int)kind].Pivot;
            s.Rod(V3(0, 0, 0), V3(0, h * .85f, 0), .26f, .17f, 7, DarkOak); s.Rod(V3(0, h * .72f, 0), V3(0, h * .9f, 0), .24f, .24f, 8, Iron);
            for (int i = 0; i < 3; i++) { float a = i * 2.094f; s.Beam(V3(Cos(a) * .5f, .08f, Sin(a) * .5f), V3(0, h * .6f, 0), .12f, .14f, Char); } return s;
        }

        /// <summary>The part that turns and tilts. Origin at the pivot, firing along +Z.</summary>
        public static Sculpt WeaponHead(WeaponKind kind)
        {
            var s = new Sculpt(40 + (int)kind);
            switch (kind)
            {
                case WeaponKind.Ballista:
                    s.Box(V3(0, 0, .35f), V3(.3f, .22f, 2.5f), DarkOak); s.Box(V3(0, 0, 1.4f), V3(.5f, .34f, .3f), Iron); s.Beam(V3(-.35f, -.1f, -.85f), V3(.35f, -.1f, -.85f), .1f, .1f, Iron);
                    for (int d = -1; d <= 1; d += 2) { s.Tube(new[] { V3(0, .03f, 1.4f), V3(d * .75f, .05f, 1.35f), V3(d * 1.45f, .07f, .85f) }, new[] { .14f, .11f, .05f }, 6, Oak, Oak); s.Beam(V3(d * 1.43f, .07f, .87f), V3(0, .15f, -.5f), .03f, .03f, Bone); }
                    s.Rod(V3(0, .17f, -.5f), V3(0, .17f, 2f), .05f, .05f, 5, PaleOak); s.Rod(V3(0, .17f, 1.9f), V3(0, .17f, 2.4f), .13f, .01f, 4, Steel); break;
                case WeaponKind.Mangonel:
                    for (int d = -1; d <= 1; d += 2) { s.Beam(V3(d * .55f, -.35f, -1.1f), V3(d * .55f, -.35f, 1.1f), .2f, .24f, DarkOak); s.Beam(V3(d * .55f, -.3f, .9f), V3(d * .5f, 1.15f, .25f), .17f, .2f, Char); s.Beam(V3(d * .55f, -.3f, -.4f), V3(d * .5f, 1.15f, .25f), .14f, .16f, Char); }
                    s.Beam(V3(-.7f, 1.15f, .25f), V3(.7f, 1.15f, .25f), .26f, .22f, DarkOak); s.Rod(V3(-.68f, -.1f, .1f), V3(.68f, -.1f, .1f), .2f, .2f, 8, Rust); s.Beam(V3(0, -.05f, .1f), V3(0, .75f, -1.75f), .15f, .18f, Oak);
                    s.Tube(new[] { V3(0, .7f, -1.75f), V3(0, .88f, -1.82f), V3(0, 1.05f, -1.88f) }, new[] { .2f, .42f, .46f }, 8, Iron, Iron); s.Box(V3(0, 1.2f, -1.86f), V3(.5f, .62f, .24f), Quaternion.Euler(-24, 8, 12), Stone, .8f); break;
                case WeaponKind.Cinderspout:
                    s.Tube(new[] { V3(0, 0, -.7f), V3(0, 0, -.35f), V3(0, 0, .3f), V3(0, 0, .6f) }, new[] { .2f, .46f, .42f, .24f }, 9, Iron, Rust); s.Tube(new[] { V3(0, 0, .5f), V3(0, .05f, 1f), V3(0, .08f, 1.45f), V3(0, .08f, 1.75f) }, new[] { .2f, .18f, .28f, .34f }, 8, Iron, Iron); s.Blob(V3(0, .08f, 1.72f), V3(.22f, .22f, .08f), Glow(Ember), Glow(Ember), 4, 8, 0);
                    for (int i = 0; i < 5; i++) { float a = i * 1.257f; s.Rod(V3(Cos(a) * .3f, .08f + Sin(a) * .3f, 1.7f), V3(Cos(a) * .34f, .08f + Sin(a) * .34f, 2.05f), .06f, .008f, 4, Iron); } s.Rod(V3(0, .3f, -.2f), V3(0, .85f, -.3f), .1f, .14f, 6, Rust); for (int d = -1; d <= 1; d += 2) s.Box(V3(d * .44f, 0, -.05f), V3(.05f, .1f, .38f), Glow(Ember, .8f)); break;
                case WeaponKind.Gravehook:
                    s.Box(V3(0, 0, .2f), V3(.34f, .26f, 2f), DarkOak); for (int d = -1; d <= 1; d += 2) s.Rod(V3(d * .24f, -.02f, -.65f), V3(d * .36f, -.02f, -.65f), .46f, .46f, 9, DarkOak); s.Rod(V3(-.26f, -.02f, -.65f), V3(.26f, -.02f, -.65f), .33f, .33f, 9, Iron); Chain(s, V3(0, .3f, -.6f), V3(0, .22f, 1f), -.06f);
                    s.Rod(V3(0, .2f, -.2f), V3(0, .2f, 1.9f), .07f, .07f, 6, Iron); s.Rod(V3(0, .2f, 1.85f), V3(0, .2f, 2.6f), .17f, .01f, 4, Steel); for (int i = 0; i < 3; i++) { float a = i * 2.094f + .52f; s.Tube(new[] { V3(0, .2f, 2f), V3(Cos(a) * .3f, .2f + Sin(a) * .3f, 1.85f), V3(Cos(a) * .4f, .2f + Sin(a) * .4f, 1.45f) }, new[] { .07f, .06f, .01f }, 4, Steel, Steel); } break;
                case WeaponKind.Runelamp:
                    for (int i = 0; i < 4; i++) { float a = i * 1.571f + .785f; s.Tube(new[] { V3(Cos(a) * .15f, -.45f, Sin(a) * .15f), V3(Cos(a) * .52f, -.05f, Sin(a) * .52f), V3(Cos(a) * .42f, .55f, Sin(a) * .42f), V3(0, 1f, 0) }, new[] { .08f, .08f, .07f, .05f }, 5, Iron, Iron); }
                    s.Rod(V3(0, .95f, 0), V3(0, 1.5f, 0), .1f, .01f, 4, Iron); s.Rod(V3(0, .15f, 0), V3(0, .72f, 0), .27f, .01f, 5, Glow(Rune)); s.Rod(V3(0, .15f, 0), V3(0, -.36f, 0), .27f, .01f, 5, Glow(Rune, .85f)); break;
            }
            return s;
        }
    }
}
