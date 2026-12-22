using UnityEngine;

namespace Wealdfall
{
    /// <summary>
    /// Four tiers from "iPhone" to "plenty to spare". Grass and shadow distance also ease up and down on
    /// their own, so a hot laptop loses a little meadow instead of its frame rate.
    /// </summary>
    public static class Quality
    {
        public static readonly string[] Names = { "Low", "Medium", "High", "Ultra" };
        public static int Tier { get; private set; } = 2;
        public static float GrassRadius { get; private set; } = 60;
        public static Meadow Meadow; public static int Fps { get; private set; } = 60;
        static readonly float[] grass = { 26, 40, 58, 80 }, shadow = { 45, 80, 130, 170 }; static readonly int[] blades = { 1100, 2400, 4200, 6000 }, tall = { 800, 1000, 1200, 1600 };
        static float ease = 1, clock; static int frames, fullW, fullH;

        public static void Init()
        {
            fullW = Display.main.systemWidth; fullH = Display.main.systemHeight;
            int first = Application.isMobilePlatform ? 0 : SystemInfo.systemMemorySize > 15000 ? 2 : 1;
            Set(PlayerPrefs.GetInt("tier", first));
        }
        public static void Set(int tier)
        {
            Tier = Mathf.Clamp(tier, 0, 3); PlayerPrefs.SetInt("tier", Tier); ease = 1; clock = 0; frames = 0;
            if (Tier == 0) Shader.EnableKeyword("WEALD_LOW"); else Shader.DisableKeyword("WEALD_LOW");
            QualitySettings.vSyncCount = Application.isMobilePlatform ? 0 : 1; Application.targetFrameRate = 60;
            QualitySettings.shadows = ShadowQuality.All; QualitySettings.shadowProjection = ShadowProjection.StableFit;
            QualitySettings.shadowCascades = Tier == 0 ? 1 : Tier == 1 ? 2 : 4; QualitySettings.shadowResolution = Tier == 0 ? ShadowResolution.Medium : Tier < 3 ? ShadowResolution.High : ShadowResolution.VeryHigh;
            QualitySettings.antiAliasing = Tier == 0 ? 0 : Tier < 3 ? 2 : 4; QualitySettings.pixelLightCount = 0; QualitySettings.anisotropicFiltering = AnisotropicFiltering.Enable;
            // Retina panels have far more pixels than this look needs
            if (!Application.isEditor && fullH > 0) { int s = Mathf.Min(fullW, fullH), l = Mathf.Max(fullW, fullH); float k = Mathf.Min(1, tall[Tier] / (float)s); bool wide = Screen.width >= Screen.height; Screen.SetResolution(Mathf.RoundToInt((wide ? l : s) * k), Mathf.RoundToInt((wide ? s : l) * k), true); }
            Apply(); if (Meadow != null) Meadow.Configure(blades[Tier]);
        }
        static void Apply() { GrassRadius = grass[Tier] * ease; QualitySettings.shadowDistance = shadow[Tier] * Mathf.Lerp(.6f, 1, (ease - .5f) * 2); }

        public static void Tick()
        {
            clock += Time.unscaledDeltaTime; frames++;
            if (clock < 1.5f) return;
            Fps = Mathf.RoundToInt(frames / clock); clock = 0; frames = 0;
            float want = Fps < 50 ? ease - .1f : Fps > 57 ? ease + .05f : ease; want = Mathf.Clamp(want, .5f, 1);
            if (Mathf.Abs(want - ease) > .001f) { ease = want; Apply(); }
        }
    }

    /// <summary>The film look: contact shadow, bloom, grain and a cold, drained palette.</summary>
    public sealed class Grade : MonoBehaviour
    {
        public static float Hurt, Fade = 1, Drain;
        Material mat; Camera cam; static readonly int Ao = Shader.PropertyToID("_AoTex"), Bloom = Shader.PropertyToID("_BloomTex"), Lens = Shader.PropertyToID("_AoLens"), Knobs = Shader.PropertyToID("_Grade");
        void Awake() { cam = GetComponent<Camera>(); var s = Resources.Load<Shader>("Shaders/Grade"); if (s != null) mat = new Material(s); }
        void Update() { cam.depthTextureMode = Quality.Tier > 0 ? DepthTextureMode.Depth : DepthTextureMode.None; }
        void OnRenderImage(RenderTexture src, RenderTexture dst)
        {
            if (mat == null) { Graphics.Blit(src, dst); return; }
            mat.SetVector(Knobs, new Vector4(Hurt, Fade, Drain, 1.2f));
            if (Quality.Tier == 0) { mat.SetTexture(Ao, Texture2D.whiteTexture); mat.SetTexture(Bloom, Texture2D.blackTexture); Graphics.Blit(src, dst, mat, 1); return; }
            int w = Mathf.Max(8, src.width / 2), h = Mathf.Max(8, src.height / 2);
            var ao = RenderTexture.GetTemporary(w, h, 0, RenderTextureFormat.R8, RenderTextureReadWrite.Linear);
            var bloom = new RenderTextureDescriptor(w, h, RenderTextureFormat.DefaultHDR, 0) { useMipMap = true, autoGenerateMips = true };
            var glow = RenderTexture.GetTemporary(bloom); glow.filterMode = FilterMode.Trilinear;
            float ty = Mathf.Tan(cam.fieldOfView * Mathf.Deg2Rad * .5f); mat.SetVector(Lens, new Vector4(ty * cam.aspect, ty, 0, 0));
            Graphics.Blit(src, ao, mat, 0); Graphics.Blit(src, glow);
            mat.SetTexture(Ao, ao); mat.SetTexture(Bloom, glow); Graphics.Blit(src, dst, mat, 1);
            RenderTexture.ReleaseTemporary(ao); RenderTexture.ReleaseTemporary(glow);
        }
    }
}
