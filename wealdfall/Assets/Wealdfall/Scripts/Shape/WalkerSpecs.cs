using UnityEngine;

namespace Wealdfall
{
    public static partial class Models
    {
        static LegSpec Leg(float hx, float hy, float hz, float rx, float rz, float px, float py, float pz, float upper, float lower, float thick, int group) => new LegSpec(new Vector3(hx, hy, hz), new Vector3(rx, 0, rz), new Vector3(px, py, pz), upper, lower, 0, thick, group);

        /// <summary>Small to large. Index matches WalkerKind. Cost is the tithe to raise one; Slain is how many giants must have fallen first.</summary>
        public static readonly WalkerSpec[] Walkers =
        {
            new WalkerSpec
            {
                Name = "Rook", Size = "Small", Blurb = "A one-warden scout on two raven legs. Nothing in the march can catch it.", Skill = "Murder", SkillText = "Loose a flock of rune-ravens at everything in front of you",
                Clearance = 3.5f, Radius = 1.7f, Height = 8, Speed = 25, Turn = 190, Hp = 260, RamPoise = 12, Helm = new Vector3(0, .62f, -.25f), MountScale = 0.62f, Ledges = false, Mounts = new[] { new Vector3(0, 0.5f, 0.95f) },
                Wheels = new[] { new WheelSpec(.98f, .35f, -1f, .5f), new WheelSpec(-.98f, .35f, -1f, .5f) },
                Legs = new[] { Leg(.72f, -.1f, -.1f, .95f, .2f, .1f, 0, -1, 2.1f, 2.2f, .25f, 0), Leg(-.72f, -.1f, -.1f, -.95f, .2f, -.1f, 0, -1, 2.1f, 2.2f, .25f, 1) }
            },
            new WalkerSpec
            {
                Name = "Palfrey", Size = "Medium small", Blurb = "A gaunt stag-courser with an open ribcage and a dead tree for a crown. Brutal on the ram.", Skill = "Trample", SkillText = "Rear up and crash down on everything beneath you", Cost = 400,
                Clearance = 6.4f, Radius = 3.4f, Height = 15, Speed = 21, Turn = 130, Hp = 420, RamPoise = 26, Helm = new Vector3(0, 1.05f, -.3f), MountScale = 0.85f, Ledges = false, Mounts = new[] { new Vector3(0, 1, 2.1f), new Vector3(0, 1, -2.6f) },
                Wheels = new[] { new WheelSpec(1.72f, .1f, .2f, .95f), new WheelSpec(-1.72f, .1f, .2f, .95f) },
                Legs = new[] { Leg(1.25f, -.3f, 2.9f, 2.3f, 3.6f, .25f, 0, -1, 4, 4.2f, .34f, 0), Leg(-1.25f, -.3f, 2.9f, -2.3f, 3.6f, -.25f, 0, -1, 4, 4.2f, .34f, 1), Leg(1.25f, -.3f, -2.7f, 2.4f, -3.3f, .25f, 0, -1, 4, 4.2f, .38f, 1), Leg(-1.25f, -.3f, -2.7f, -2.4f, -3.3f, -.25f, 0, -1, 4, 4.2f, .38f, 0) }
            },
            new WalkerSpec
            {
                Name = "Steeple", Size = "Medium", Blurb = "A bell tower that learned to walk upright. Its toll can bring a giant to its knees.", Skill = "Toll", SkillText = "Ring the great bell: heavy stagger to all foes nearby", Cost = 900,
                Clearance = 8.4f, Radius = 3.2f, Height = 26, Speed = 17.5f, Turn = 105, Hp = 560, RamPoise = 18, Helm = new Vector3(0, 1.15f, 1.5f), MountScale = 1f, Ledges = true, Mounts = new[] { new Vector3(0, 1.1f, 2.4f), new Vector3(2.35f, 1.05f, 0.5f), new Vector3(-2.35f, 1.05f, 0.5f) },
                Wheels = new[] { new WheelSpec(0, 5.35f, .72f, 1.02f, .6f, false, true), new WheelSpec(2.02f, .3f, -1.95f, .92f), new WheelSpec(-2.02f, .3f, -1.95f, .92f) },
                Legs = new[] { Leg(1.5f, -.2f, -.2f, 2.1f, .4f, .15f, 0, -1, 5, 5.2f, .52f, 0), Leg(-1.5f, -.2f, -.2f, -2.1f, .4f, -.15f, 0, -1, 5, 5.2f, .52f, 1) }
            },
            new WalkerSpec
            {
                Name = "Bastion", Size = "Medium", Blurb = "A drowned keep that crawled out on six legs. Slow, stubborn, and roomy enough for four weapons.", Skill = "Broadside", SkillText = "Fire every weapon on the walls at once, ready or not", Cost = 900,
                Clearance = 5.4f, Radius = 4.6f, Height = 22, Speed = 14.5f, Turn = 80, Hp = 780, RamPoise = 22, Helm = new Vector3(0, 1.35f, 2.3f), MountScale = 1.1f, Ledges = true, Mounts = new[] { new Vector3(0, 1.35f, 4.3f), new Vector3(3.35f, 1.25f, 1.2f), new Vector3(-3.35f, 1.25f, 1.2f), new Vector3(0, 1.35f, -4.8f) },
                Wheels = new[] { new WheelSpec(0, 9.6f, -4f, 2.7f, 1, true), new WheelSpec(3.05f, 0, 1.75f, 1.05f), new WheelSpec(-3.05f, 0, 1.75f, 1.05f), new WheelSpec(3.05f, 0, -1.75f, 1.05f), new WheelSpec(-3.05f, 0, -1.75f, 1.05f) },
                Legs = new[] { Leg(2.2f, -.4f, 3.4f, 4.4f, 4.4f, 1, .9f, .3f, 3.6f, 4.6f, .46f, 0), Leg(-2.2f, -.4f, 3.4f, -4.4f, 4.4f, -1, .9f, .3f, 3.6f, 4.6f, .46f, 1), Leg(2.4f, -.4f, 0, 5.1f, 0, 1, .9f, 0, 3.6f, 4.6f, .46f, 1), Leg(-2.4f, -.4f, 0, -5.1f, 0, -1, .9f, 0, 3.6f, 4.6f, .46f, 0), Leg(2.2f, -.4f, -3.4f, 4.4f, -4.4f, 1, .9f, -.3f, 3.6f, 4.6f, .46f, 0), Leg(-2.2f, -.4f, -3.4f, -4.4f, -4.4f, -1, .9f, -.3f, 3.6f, 4.6f, .46f, 1) }
            },
            new WalkerSpec
            {
                Name = "Wyrmkeel", Size = "Medium large", Blurb = "A northern longship that outlived its sea and strides on eight oar-legs. Its keel clears a giant's back.", Skill = "Wyrmfire", SkillText = "The prow breathes a lane of ember", Cost = 3000, Slain = 1,
                Clearance = 17, Radius = 8, Height = 46, Speed = 16, Turn = 48, Hp = 1700, RamPoise = 40, Helm = new Vector3(0, 2.15f, 4), MountScale = 1.75f, Ledges = false, Mounts = new[] { new Vector3(0, 2.1f, 10.5f), new Vector3(2.7f, 2.05f, 6.2f), new Vector3(-2.7f, 2.05f, 6.2f), new Vector3(3, 2.05f, -2.4f), new Vector3(-3, 2.05f, -2.4f) },
                Wheels = new[] { new WheelSpec(5.1f, .1f, 6.1f, 2f), new WheelSpec(-5.1f, .1f, 6.1f, 2f), new WheelSpec(5.4f, .1f, 0, 2f), new WheelSpec(-5.4f, .1f, 0, 2f), new WheelSpec(5.1f, .1f, -6.1f, 2f), new WheelSpec(-5.1f, .1f, -6.1f, 2f) },
                Legs = new[]
                {
                    Leg(3.4f, -1, 9, 8.6f, 12, 1, .8f, .2f, 10, 13.5f, .95f, 0), Leg(-3.4f, -1, 9, -8.6f, 12, -1, .8f, .2f, 10, 13.5f, .95f, 1), Leg(4, -1.2f, 3.2f, 9.8f, 4, 1, .8f, 0, 10, 13.5f, .95f, 1), Leg(-4, -1.2f, 3.2f, -9.8f, 4, -1, .8f, 0, 10, 13.5f, .95f, 0),
                    Leg(4, -1.2f, -3.2f, 9.8f, -4, 1, .8f, 0, 10, 13.5f, .95f, 0), Leg(-4, -1.2f, -3.2f, -9.8f, -4, -1, .8f, 0, 10, 13.5f, .95f, 1), Leg(3.4f, -1, -9, 8.6f, -12, 1, .8f, -.2f, 10, 13.5f, .95f, 1), Leg(-3.4f, -1, -9, -8.6f, -12, -1, .8f, -.2f, 10, 13.5f, .95f, 0),
                }
            },
            new WalkerSpec
            {
                Name = "Stavehall", Size = "Large", Blurb = "A stave-hall raised from a drowned forest, walking on two trunks. Giants look up at it.", Skill = "Hearthquake", SkillText = "Bring one foot down hard enough to throw a giant off balance", Cost = 8000, Slain = 2,
                Clearance = 23, Radius = 9.5f, Height = 64, Speed = 13.5f, Turn = 40, Hp = 2900, RamPoise = 60, Helm = new Vector3(0, 2.1f, 8.6f), MountScale = 2.2f, Ledges = true, Mounts = new[] { new Vector3(0, 2.05f, 10.4f), new Vector3(8.6f, 2, 6), new Vector3(-8.6f, 2, 6), new Vector3(8.8f, 2, 0), new Vector3(-8.8f, 2, 0), new Vector3(5.2f, 2.05f, 9.4f), new Vector3(-5.2f, 2.05f, 9.4f) },
                Wheels = new[] { new WheelSpec(0, 14.6f, -9.6f, 5.4f, .7f, true), new WheelSpec(7.6f, -1.8f, -.5f, 3.1f), new WheelSpec(-7.6f, -1.8f, -.5f, 3.1f) },
                Legs = new[] { Leg(4.6f, -2.2f, -.5f, 6.2f, 1, .15f, 0, -1, 13.2f, 13.6f, 1.75f, 0), Leg(-4.6f, -2.2f, -.5f, -6.2f, 1, -.15f, 0, -1, 13.2f, 13.6f, 1.75f, 1) }
            },
        };
    }
}
