// Heavy moving cloud over a pale horizon, with the sun burning through.
Shader "Wealdfall/Sky"
{
    SubShader
    {
        Tags { "Queue"="Background" "RenderType"="Background" "PreviewType"="Skybox" }
        Cull Off ZWrite Off
        Pass
        {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #pragma target 3.0
            #include "UnityCG.cginc"
            half4 _SkyTop, _SkyHaze, _SkySun, _CloudDark, _CloudLit;
            float4 _SkySunDir;   // w: 1 = stars out
            float _SkyDetail;    // cloud octaves: 3 on phones, 5 on desktop
            struct v2f { float4 pos : SV_POSITION; float3 dir : TEXCOORD0; };
            v2f vert (appdata_base v) { v2f o; o.pos = UnityObjectToClipPos(v.vertex); o.dir = v.vertex.xyz; return o; }
            float hash (float2 p) { p = frac(p * float2(123.34, 345.45)); p += dot(p, p + 34.345); return frac(p.x * p.y); }
            float noise (float2 p)
            {
                float2 i = floor(p), f = frac(p); f = f * f * (3 - 2 * f);
                return lerp(lerp(hash(i), hash(i + float2(1, 0)), f.x), lerp(hash(i + float2(0, 1)), hash(i + float2(1, 1)), f.x), f.y);
            }
            float fbm (float2 p)
            {
                float a = .5, r = 0;
                for (int i = 0; i < 5; i++) { r += a * noise(p) * step(i, _SkyDetail - .5); p = p * 2.1 + 3; a *= .5; }
                return r;
            }
            half4 frag (v2f i) : SV_Target
            {
                float3 d = normalize(i.dir); float y = max(d.y, 0);
                float3 sun = _SkySunDir.xyz;
                half3 c = lerp(_SkyHaze.rgb, _SkyTop.rgb, pow(y, .55));
                float star = step(.9975, hash(floor(d.xz / (y + .3) * 160))) * _SkySunDir.w * smoothstep(.05, .4, y);
                c += star * .8;
                float2 p = d.xz / (y + .12) * 1.4 + _Time.y * .006;
                float k = fbm(p), k2 = fbm(p + sun.xz * .25);
                float cover = smoothstep(.30, .56, k) * smoothstep(0, .16, y);
                c = lerp(c, lerp(_CloudDark.rgb, _CloudLit.rgb, saturate(.42 + (k - k2) * 3)), cover * .93);
                float q = saturate(dot(d, sun));
                c += _SkySun.rgb * (pow(q, 900) * 3 * (1 - cover * .8) + pow(q, 9) * .25);
                return half4(c, 1);
            }
            ENDCG
        }
    }
}
