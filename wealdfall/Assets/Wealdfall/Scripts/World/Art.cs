using System;
using System.Collections.Generic;
using UnityEngine;
using UnityEngine.Rendering;

namespace Wealdfall
{
    /// <summary>Turns Sculpts into meshes and holds the handful of materials the game uses.</summary>
    public static class Art
    {
        public static Material Lit, Grass, Water, Sky, Glow;
        static readonly Dictionary<string, Mesh> cache = new Dictionary<string, Mesh>();
        static readonly int FlashId = Shader.PropertyToID("_Flash");
        static MaterialPropertyBlock block;

        public static void Init()
        {
            Material M(string n) { var s = Resources.Load<Shader>("Shaders/" + n); if (s == null) Debug.LogError("Wealdfall: missing shader " + n); return new Material(s != null ? s : Shader.Find("Diffuse")); }
            Lit = M("Lit"); Grass = M("Grass"); Water = M("Water"); Sky = M("Sky"); Glow = M("Glow");
            block = new MaterialPropertyBlock();
            var d = new Texture2D(Textures.Size, Textures.Size, TextureFormat.RGBA32, true, true) { name = "Detail", wrapMode = TextureWrapMode.Repeat, filterMode = FilterMode.Trilinear, anisoLevel = 4 };
            d.LoadRawTextureData(Pad(Textures.Detail(), d)); d.Apply(true, true); Shader.SetGlobalTexture("_WealdDetail", d);
        }

        /// <summary>Raw upload wants room for the mip chain; Apply fills it in.</summary>
        static byte[] Pad(byte[] top, Texture2D t) { var all = new byte[t.GetRawTextureData().Length]; Buffer.BlockCopy(top, 0, all, 0, top.Length); return all; }

        public static Mesh ToMesh(Sculpt s, string name)
        {
            int n = s.V.Count; var idx = new int[n]; var col = new Color32[n]; var uv = new Vector2[n];
            for (int i = 0; i < n; i++) { idx[i] = i; col[i] = s.C[i]; uv[i] = new Vector2(s.K[i], 0); }
            var m = new Mesh { name = name, indexFormat = n > 65000 ? IndexFormat.UInt32 : IndexFormat.UInt16 };
            m.SetVertices(s.V); m.SetNormals(s.N); m.colors32 = col; m.uv = uv; m.SetTriangles(idx, 0); m.RecalculateBounds();
            return m;
        }
        /// <summary>
        /// Builds a mesh once per key and shares it from then on. A mesh imported at
        /// Resources/Models/&lt;key&gt; (from Blender, say) is used in place of the built-in one.
        /// </summary>
        public static Mesh Get(string key, Func<Sculpt> make)
        {
            if (!cache.TryGetValue(key, out var m) || m == null) { m = Resources.Load<Mesh>("Models/" + key); cache[key] = m = m != null ? m : ToMesh(make(), key); }
            return m;
        }
        public static Transform Put(string name, Mesh mesh, Transform parent, Vector3 local, Material mat = null, bool shadow = true)
        {
            var g = new GameObject(name); g.transform.SetParent(parent, false); g.transform.localPosition = local;
            g.AddComponent<MeshFilter>().sharedMesh = mesh;
            var r = g.AddComponent<MeshRenderer>(); r.sharedMaterial = mat != null ? mat : Lit;
            r.shadowCastingMode = shadow ? ShadowCastingMode.On : ShadowCastingMode.Off; r.receiveShadows = mat == null || mat == Lit || mat == Grass;
            r.lightProbeUsage = LightProbeUsage.Off; r.reflectionProbeUsage = ReflectionProbeUsage.Off;
            return g.transform;
        }
        public static Transform Empty(string name, Transform parent, Vector3 local) { var t = new GameObject(name).transform; t.SetParent(parent, false); t.localPosition = local; return t; }

        /// <summary>Whitens a whole creature for a moment when it is struck.</summary>
        public static void Flash(Renderer[] rs, float k)
        {
            if (rs == null) return;
            block.SetFloat(FlashId, k);
            foreach (var r in rs) if (r != null) { if (k <= 0) r.SetPropertyBlock(null); else r.SetPropertyBlock(block); }
        }
    }
}
