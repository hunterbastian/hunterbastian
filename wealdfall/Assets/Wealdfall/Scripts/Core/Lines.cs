using System.Collections.Generic;

namespace Wealdfall
{
    /// <summary>Everything spoken, for subtitles. Keys match Tools/elevenlabs/sounds.json.</summary>
    public static class Lines
    {
        public static readonly Dictionary<string, string> All = new Dictionary<string, string>
        {
            { "intro_1", "They called it the Green March, when there was green enough to name it for." },
            { "intro_2", "Then three great beasts came down out of the old hills, and forty years of war could not turn them." },
            { "intro_3", "The oaks still remember the runes. Wake one, warden. Climb up. There is nobody left to send but you." },
            { "shrine_lit", "There. One more light the dark must reckon with." },
            { "shrine_rest_1", "Sit. The road is no shorter for being walked tired." },
            { "shrine_rest_2", "Set your iron down a while. The bell will wake us if they come." },
            { "shrine_rest_3", "I kept a candle for you. I keep one for everybody. Most of them I put out myself." },
            { "fallen_1", "The March takes back another." },
            { "fallen_2", "A bell rings somewhere, and you are not done." },
            { "fallen_3", "So the grass closes over. So the candle gutters, and holds." },
            { "fallen_4", "Wardens have died here before you. None of them died quietly." },
            { "walker_lost", "The runes go cold. Your walker is only timber now, and you are only small." },
            { "vharn_wakes", "Vharn, the Gate-Eater. No wall in the march was ever built thick enough." },
            { "ossuar_wakes", "Ossuar, the Long Mourner. The last of its kind, and it has been calling for a hundred years." },
            { "eldrith_wakes", "Eldrith, the Thorn Mother. She has not forgotten the night we burned her nest." },
            { "vharn_falls", "The gate is shut at last. Let him starve in peace." },
            { "ossuar_falls", "Lower your eyes. It called for a hundred years, and we were the only ones who came." },
            { "eldrith_falls", "The quills fall still. Somewhere out there, an egg goes cold." },
            { "giant_toppled", "It is down! Now, warden, while the ground still shakes!" },
            { "march_free", "Three beasts lie still, and there is rain on the hills. Give it a few springs. It may yet deserve its name." },
            { "pilgrim_1", "If the ground jumps twice, run. If it stops jumping, run faster." },
            { "pilgrim_2", "My mother says the walkers were trees that volunteered. I like to think so." },
            { "pilgrim_3", "Mind the barrows after dusk. The old lords still count their spoons." },
            { "pilgrim_4", "I heard a chapel bell out on the moor last night. There is no chapel on the moor." },
            { "pilgrim_5", "Carrion runners follow the big ones about. Wherever there is a pack, something worse has just left." },
            { "pilgrim_6", "We had eleven when we set out. I keep setting eleven bowls." },
            { "pilgrim_7", "Strike the legs, my father used to say. He was right, too. He was only slow." },
            { "pilgrim_8", "Is it true there are flowers past the river? You need not answer. Only tell me if it is true." },
            { "keeper_1", "Oak forgives a great deal. Feed it sap, mind its knees, and do not ask it to swim." },
            { "keeper_2", "Before the war I rang this bell for weddings. It does not seem to know the difference." },
            { "keeper_3", "Pity them if you can, those beasts. Then put them down. Both things are owed." },
            { "keeper_4", "Go gently. And if you cannot go gently, go loudly, so that I know which way to pray." },
        };
        public static readonly string[] Pilgrim =
        {
            All["pilgrim_1"],
            All["pilgrim_2"],
            All["pilgrim_3"],
            All["pilgrim_4"],
            All["pilgrim_5"],
            All["pilgrim_6"],
            All["pilgrim_7"],
            All["pilgrim_8"],
        };
    }
}
