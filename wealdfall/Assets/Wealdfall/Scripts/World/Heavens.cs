using System.Collections.Generic;
using UnityEngine;

namespace Wealdfall
{
    /// <summary>Sun, sky and mist. The hour comes from the shared march clock, so everyone sees the same dusk.</summary>
    public sealed class Heavens : MonoBehaviour
    {
        public Light Sun; public static float Hour = .36f; // 0 midnight, .5 noon
        const float DayLength = 960f;
        struct Key { public float At; public Color Top, Haze, Sun, Dark, Lit; public float Bright, Amb; }
        static Color C(float r, float g, float b) => new Color(r, g, b);
        static readonly Key night = new Key { Top = C(.05f, .075f, .115f), Haze = C(.12f, .155f, .19f), Sun = C(.46f, .60f, .80f), Dark = C(.035f, .045f, .065f), Lit = C(.16f, .20f, .26f), Bright = 1.1f, Amb = 1.25f };
        static readonly Key noon = new Key { Top = C(.15f, .20f, .25f), Haze = C(.34f, .375f, .38f), Sun = C(1f, .76f, .52f), Dark = C(.10f, .115f, .135f), Lit = C(.52f, .47f, .40f), Bright = 2.9f, Amb = 1.15f };
        static readonly Key[] keys =
        {
            At(0, night), At(.21f, night),
            new Key { At = .29f, Top = C(.13f, .17f, .23f), Haze = C(.40f, .34f, .29f), Sun = C(1f, .60f, .32f), Dark = C(.10f, .095f, .11f), Lit = C(.60f, .42f, .29f), Bright = 2.3f, Amb = 1f },
            At(.40f, noon), At(.64f, noon),
            new Key { At = .75f, Top = C(.11f, .13f, .19f), Haze = C(.40f, .28f, .21f), Sun = C(1f, .46f, .20f), Dark = C(.10f, .08f, .095f), Lit = C(.62f, .33f, .20f), Bright = 2.3f, Amb = .95f },
            At(.83f, night), At(1, night),
        };
        static Key At(float t, Key k) { k.At = t; return k; }
        static readonly Vector4[] lamp = new Vector4[6], tint = new Vector4[6]; static readonly List<Vector4> near = new List<Vector4>(); float wait;
        /// <summary>Lights that move or come and go: shrines and rune-lit walkers. w is reach; negative means rune light.</summary>
        public static readonly List<Vector4> Glows = new List<Vector4>();

        public static Heavens Build()
        {
            var h = new GameObject("Heavens").AddComponent<Heavens>(); UnityEngine.Rendering.GraphicsSettings.lightsUseLinearIntensity = true;
            h.Sun = h.gameObject.AddComponent<Light>(); h.Sun.type = LightType.Directional; h.Sun.shadows = LightShadows.Soft; h.Sun.shadowBias = .06f; h.Sun.shadowNormalBias = .5f; h.Sun.shadowStrength = 1;
            RenderSettings.skybox = Art.Sky; RenderSettings.sun = h.Sun; RenderSettings.fog = false; RenderSettings.defaultReflectionMode = UnityEngine.Rendering.DefaultReflectionMode.Custom;
            h.Apply(); return h;
        }
        void Update() { if (Game.Playing) Hour = Mathf.Repeat(.36f + (float)(Game.MarchTime / DayLength), 1); Apply(); if ((wait -= Time.deltaTime) <= 0) { wait = .25f; Lamps(); } }

        void Apply()
        {
            int i = 0; while (i < keys.Length - 2 && Hour > keys[i + 1].At) i++;
            Key a = keys[i], b = keys[i + 1]; float t = Mathf.SmoothStep(0, 1, Mathf.InverseLerp(a.At, b.At, Hour));
            Color top = Color.Lerp(a.Top, b.Top, t), haze = Color.Lerp(a.Haze, b.Haze, t), sun = Color.Lerp(a.Sun, b.Sun, t);
            bool dark = Hour < .24f || Hour > .79f; float arc = dark ? Mathf.Repeat(Hour - .79f, 1) / .45f : (Hour - .24f) / .55f; // the moon takes the same road
            transform.rotation = Quaternion.Euler(Mathf.Sin(arc * Mathf.PI) * 34 + 11, Mathf.Lerp(-70, 110, arc), 0);
            Sun.color = sun; Sun.intensity = Mathf.Lerp(a.Bright, b.Bright, t) * Mathf.Clamp01(Mathf.Min(Mathf.Abs(Hour - .24f), Mathf.Abs(Hour - .79f)) * 40 + .1f);
            float amb = Mathf.Lerp(a.Amb, b.Amb, t); Vector4 lt = Lin(top), lh = Lin(haze), ls = Lin(sun);
            Shader.SetGlobalVector("_AmbSky", Vector4.Lerp(lh, lt, .45f) * amb); Shader.SetGlobalVector("_AmbSide", lh * (.72f * amb)); Shader.SetGlobalVector("_AmbGround", Lin(C(.17f, .19f, .13f)) * amb);
            Shader.SetGlobalVector("_WealdFog", new Vector4(.00085f, .62f, 16, dark ? .12f : .35f)); Vector3 d = -transform.forward;
            Shader.SetGlobalVector("_SkySunDir", new Vector4(d.x, d.y, d.z, dark ? 1 : 0)); Shader.SetGlobalVector("_SkyTop", lt); Shader.SetGlobalVector("_SkyHaze", lh); Shader.SetGlobalVector("_SkySun", ls * (dark ? .3f : 1)); Shader.SetGlobalVector("_CloudDark", Lin(Color.Lerp(a.Dark, b.Dark, t))); Shader.SetGlobalVector("_CloudLit", Lin(Color.Lerp(a.Lit, b.Lit, t)));
            Shader.SetGlobalFloat("_SkyDetail", Quality.Tier == 0 ? 3 : 5);
        }
        /// <summary>The six nearest fires and rune-lights reach the shader; no Unity lights are spent on them.</summary>
        void Lamps()
        {
            var cam = Camera.main; if (cam == null) return; Vector3 eye = cam.transform.position; near.Clear(); void Add(Vector4 l) { if (((Vector3)l - eye).sqrMagnitude < 150 * 150) near.Add(l); }
            foreach (var f in March.Fires) Add(new Vector4(f.x, f.y, f.z, 15)); foreach (var g in Glows) Add(g);
            near.Sort((x, y) => ((Vector3)x - eye).sqrMagnitude.CompareTo(((Vector3)y - eye).sqrMagnitude));
            for (int i = 0; i < 6; i++) { bool on = i < near.Count; bool rune = on && near[i].w < 0; lamp[i] = on ? new Vector4(near[i].x, near[i].y, near[i].z, Mathf.Abs(near[i].w)) : Vector4.zero; tint[i] = Lin(rune ? C(.3f, .8f, .65f) : C(1, .5f, .18f)) * (rune ? 2.4f : 2.2f + Mathf.PerlinNoise(Time.time * 5, i * 7) * .5f); }
            Shader.SetGlobalVectorArray("_WealdLamp", lamp); Shader.SetGlobalVectorArray("_WealdLampTint", tint);
            if (Random.value < .5f && near.Count > 0 && near[0].w > 0) Fx.Ember(near[0]);
        }
        /// <summary>Global shader colours skip Unity's automatic conversion, so convert here.</summary>
        static Vector4 Lin(Color c) => QualitySettings.activeColorSpace == ColorSpace.Linear ? c.linear : c;
    }
}
