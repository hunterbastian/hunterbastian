using UnityEngine;

namespace Wealdfall
{
    public enum Act : byte { None, Light, Light2, Heavy, Block, Parry, Roll, Drink, Hurt, Fallen, Plunge, Pilot }

    /// <summary>A jointed person posed by formula: no clips, no animator. Shared by the player, other wardens and barrow-wights.</summary>
    public sealed class Humanoid
    {
        sealed class Joint { public Transform T; public Vector3 Now, Want; }
        readonly Transform root, hips; readonly Joint torso, head, cloak, rArm, rFore, lArm, lFore, rThigh, rShin, lThigh, lShin; float phase, crouch; Vector3 spin;
        static readonly float[] spans = { 0, .55f, .55f, 1.05f, 0, .5f, .6f, 1.2f, .4f, 0, 1.6f, 0 };
        public static float Span(Act a) => spans[(int)a];
        public Transform Blade { get; }

        public Humanoid(Transform parent, int look, int hue, float scale = 1)
        {
            Color cloth = look == 1 ? new Color(.2f, .19f, .17f) : Models.Heraldry[hue]; string key = $"person{look}_{(look == 1 ? 0 : hue)}_";
            Transform P(string part, Transform on, Vector3 at) => Art.Put(part, Art.Get(key + part, () => Models.Person(part, look, cloth)), on, at); Joint J(Transform t) => new Joint { T = t };
            root = Art.Empty("Rig", parent, Vector3.zero); root.localScale = Vector3.one * scale; hips = Art.Empty("Hips", root, new Vector3(0, .92f, 0));
            torso = J(P("torso", hips, new Vector3(0, .03f, 0))); head = J(P("head", torso.T, new Vector3(0, .62f, 0))); cloak = J(P("cloak", torso.T, new Vector3(0, .57f, -.2f)));
            rArm = J(P("upperarm", torso.T, new Vector3(.33f, .5f, 0))); rFore = J(P("forearm", rArm.T, new Vector3(0, -.28f, 0))); lArm = J(P("upperarm", torso.T, new Vector3(-.33f, .5f, 0))); lFore = J(P("forearm", lArm.T, new Vector3(0, -.28f, 0)));
            rThigh = J(P("thigh", hips, new Vector3(.12f, 0, 0))); rShin = J(P("shin", rThigh.T, new Vector3(0, -.42f, 0))); lThigh = J(P("thigh", hips, new Vector3(-.12f, 0, 0))); lShin = J(P("shin", lThigh.T, new Vector3(0, -.42f, 0)));
            Blade = P(look == 2 ? "staff" : "sword", rFore.T, new Vector3(0, -.32f, .01f)); Blade.localRotation = Quaternion.Euler(25, -8, 0); if (look != 2) { var s = P("shield", lFore.T, new Vector3(-.08f, -.18f, .08f)); s.localRotation = Quaternion.Euler(80, -18, 0); }
        }

        /// <param name="u">Seconds into the act.</param>
        public void Pose(Act act, float u, float speed, float dt)
        {
            float span = Span(act), k = span > 0 ? Mathf.Clamp01(u / span) : 1, run = Mathf.Clamp01(speed / 6), snap = act == Act.None || act == Act.Block ? 14 : 26, sit = 0; Vector3 turn = Vector3.zero; phase += speed * dt * Mathf.Lerp(2.6f, 1.75f, run); float s = Mathf.Sin(phase), c = Mathf.Cos(phase), breathe = Mathf.Sin(Time.time * 1.7f) * 1.5f;
            void W(Joint j, float x, float y = 0, float z = 0) => j.Want = new Vector3(x, y, z);
            W(torso, run * 9 + breathe, -s * run * 8); W(head, -run * 6, s * run * 6); W(cloak, 6 + run * 34 + Mathf.Sin(Time.time * 6) * run * 6);
            W(rThigh, -s * run * 42 - 2); W(lThigh, s * run * 42 + 6); W(rShin, Mathf.Max(0, c) * run * 62 + 5); W(lShin, Mathf.Max(0, -c) * run * 62 + 5);
            W(rArm, -18 + s * run * 34, 0, 12); W(rFore, -48 - run * 20); W(lArm, -24 - s * run * 20, 0, -14); W(lFore, -66 - run * 10);
            switch (act)
            {
                case Act.Light: { float w = Swing(k, .3f, .58f); W(rArm, Mathf.Lerp(-168, -28, w), Mathf.Lerp(18, -48, w), 20); W(rFore, Mathf.Lerp(-82, -8, w)); W(torso, Mathf.Lerp(-6, 20, w), Mathf.Lerp(32, -34, w)); W(rThigh, -34); W(rShin, 28); W(lThigh, 26); break; }
                case Act.Light2: { float w = Swing(k, .3f, .58f); W(rArm, -86, Mathf.Lerp(-80, 62, w), 0); W(rFore, Mathf.Lerp(-70, -6, w)); W(torso, 10, Mathf.Lerp(-46, 42, w)); W(lThigh, -34); W(lShin, 28); W(rThigh, 26); break; }
                case Act.Heavy: { float w = Swing(k, .42f, .6f); W(rArm, Mathf.Lerp(-196, -34, w), -14, 6); W(lArm, Mathf.Lerp(-190, -44, w), 24, 0); W(rFore, Mathf.Lerp(-60, -6, w)); W(lFore, Mathf.Lerp(-70, -20, w)); W(torso, Mathf.Lerp(-20, 42, w)); W(rThigh, -48); W(rShin, 46); W(lThigh, 34); sit = w * .16f; break; }
                case Act.Block: W(lArm, -72, 38, -8); W(lFore, -78); W(torso, 8, 22); W(rArm, -10, 0, 22); break;
                case Act.Parry: { float w = Swing(k, .05f, .4f); W(lArm, -86, Mathf.Lerp(-30, 72, w), 0); W(lFore, -50); W(torso, 4, Mathf.Lerp(30, -30, w)); break; }
                case Act.Roll: turn = new Vector3(Mathf.SmoothStep(0, 360, k), 0, 0); sit = Mathf.Sin(k * Mathf.PI) * .5f; W(torso, 58 * Mathf.Sin(k * Mathf.PI)); W(rThigh, -96); W(lThigh, -96); W(rShin, 116); W(lShin, 116); W(rArm, -70); W(lArm, -70); break;
                case Act.Drink: W(rArm, -58, -34, 0); W(rFore, k < .2f ? -60 : -132); W(head, k > .25f && k < .8f ? -26 : 0); break;
                case Act.Hurt: W(torso, -20 * (1 - k), 14); W(head, 16); W(rArm, -36, 0, 40); W(lArm, -36, 0, -40); break;
                case Act.Fallen: turn = new Vector3(-86 * Mathf.Clamp01(u * 1.6f), 0, 0); sit = .74f * Mathf.Clamp01(u * 1.6f); W(rArm, -10, 0, 58); W(lArm, -14, 0, -52); W(rThigh, -12); W(lThigh, 4); break;
                case Act.Plunge: { float w = Swing(k, .5f, .62f); W(rArm, Mathf.Lerp(-188, -62, w), -20, 0); W(lArm, Mathf.Lerp(-188, -62, w), 20, 0); W(rFore, Mathf.Lerp(-40, -20, w)); W(lFore, Mathf.Lerp(-40, -20, w)); W(torso, Mathf.Lerp(-16, 48, w)); W(rThigh, -58); W(rShin, 70); W(lThigh, 30); W(lShin, 40); sit = w * .3f; break; }
                case Act.Pilot: W(rArm, -56, -8, 4); W(lArm, -56, 8, -4); W(rFore, -34); W(lFore, -34); W(torso, 8); W(rThigh, -14); W(lThigh, 10); break;
            }
            float e = 1 - Mathf.Exp(-snap * dt); foreach (var j in new[] { torso, head, cloak, rArm, rFore, lArm, lFore, rThigh, rShin, lThigh, lShin }) { j.Now = Vector3.Lerp(j.Now, j.Want, e); j.T.localRotation = Quaternion.Euler(j.Now); }
            crouch = Mathf.Lerp(crouch, sit, e); spin = act == Act.Roll || act == Act.Fallen ? turn : Vector3.zero; hips.localPosition = new Vector3(0, .92f - crouch + Mathf.Abs(c) * run * .05f, 0); hips.localRotation = Quaternion.Euler(spin);
        }
        static float Swing(float k, float from, float to) => k < from ? 0 : Mathf.SmoothStep(0, 1, (k - from) / (to - from));
        public void Show(bool on) { if (root.gameObject.activeSelf != on) root.gameObject.SetActive(on); }
    }
}
