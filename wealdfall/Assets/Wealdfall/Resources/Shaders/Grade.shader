// Pass 0: ambient occlusion from depth. Pass 1: bloom, film curve, colour, grain, vignette.
Shader "Hidden/Wealdfall/Grade"
{
    Properties { _MainTex ("", 2D) = "white" {} }
    CGINCLUDE
    #include "UnityCG.cginc"
    sampler2D _MainTex; float4 _MainTex_TexelSize;
    UNITY_DECLARE_DEPTH_TEXTURE(_CameraDepthTexture);
    float Eye (float2 uv) { return LinearEyeDepth(SAMPLE_DEPTH_TEXTURE_LOD(_CameraDepthTexture, float4(uv, 0, 0))); }
    // Direct3D and Metal can hand image effects an upside-down source; depth is always the right way up.
    float2 DepthUv (float2 uv)
    {
        #if UNITY_UV_STARTS_AT_TOP
        if (_MainTex_TexelSize.y < 0) uv.y = 1 - uv.y;
        #endif
        return uv;
    }
    ENDCG
    SubShader
    {
        Cull Off ZWrite Off ZTest Always
        Pass
        {
            CGPROGRAM
            #pragma vertex vert_img
            #pragma fragment frag
            #pragma target 3.0
            float4 _AoLens; // xy: view-space size of the screen at depth 1
            float3 At (float2 uv) { float z = Eye(uv); return float3((uv * 2 - 1) * _AoLens.xy * z, z); }
            half4 frag (v2f_img i) : SV_Target
            {
                i.uv = DepthUv(i.uv);
                float3 p = At(i.uv);
                if (p.z > 260) return 1;
                float2 e = _MainTex_TexelSize.xy * 2; // this pass runs at half size
                float3 l = p - At(i.uv - float2(e.x, 0)), r = At(i.uv + float2(e.x, 0)) - p, d = p - At(i.uv - float2(0, e.y)), u = At(i.uv + float2(0, e.y)) - p;
                float3 n = normalize(cross(abs(u.z) < abs(d.z) ? u : d, abs(l.z) < abs(r.z) ? l : r));
                if (n.z > 0) n = -n;
                float2 px = floor(i.uv / e); float spin = (fmod(px.x, 4) * 4 + fmod(px.y, 4)) * .3927, reach = lerp(.8, 2.6, saturate(p.z / 60)), sum = 0;
                for (int k = 0; k < 10; k++)
                {
                    float a = spin + k * 2.4, q = (k + .5) / 10;
                    float2 o = float2(cos(a), sin(a)) * q * reach / p.z / _AoLens.xy * .5;
                    float3 v = At(i.uv + o) - p; float len = length(v);
                    sum += saturate(dot(n, v) / (len + .001) - .12) * saturate(1.4 - len / reach);
                }
                return saturate(1 - sum * .19);
            }
            ENDCG
        }
        Pass
        {
            CGPROGRAM
            #pragma vertex vert_img
            #pragma fragment frag
            #pragma target 3.0
            sampler2D _AoTex, _BloomTex; float4 _AoTex_TexelSize;
            float4 _Grade; // x hurt, y fade to black, z drain of colour, w exposure
            half4 frag (v2f_img i) : SV_Target
            {
                half3 c = tex2D(_MainTex, i.uv).rgb; float2 e = _AoTex_TexelSize.xy;
                half ao = (tex2D(_AoTex, i.uv + e * float2(-.5, -.5)).r + tex2D(_AoTex, i.uv + e * float2(1.5, -.5)).r + tex2D(_AoTex, i.uv + e * float2(-.5, 1.5)).r + tex2D(_AoTex, i.uv + e * float2(1.5, 1.5)).r) * .25;
                c *= ao;
                half3 b = 0; [unroll] for (int k = 2; k < 7; k++) b += max(tex2Dlod(_BloomTex, float4(i.uv, 0, k)).rgb - .55, 0) * .10 + tex2Dlod(_BloomTex, float4(i.uv, 0, k)).rgb * .012;
                c = (c + min(b, 4)) * _Grade.w; c = max(c, 0);
                c = saturate((c * (2.51 * c + .03)) / (c * (2.43 * c + .59) + .14));
                half l = dot(c, half3(.3, .59, .11));
                c = lerp(c, l.xxx, saturate(.30 + _Grade.z));
                c = lerp(c * half3(.90, 1.0, 1.05), c * half3(1.07, 1.0, .90), saturate(l * 2.2));
                float2 d = i.uv - .5; float v = dot(d, d);
                c *= 1 - v * 1.15;
                float g = frac(sin(dot(i.uv + frac(_Time.y), float2(12.9898, 78.233))) * 43758.5453) - .5;
                c *= 1 + g * .13;
                c = lerp(c, half3(.22, .01, .005), saturate(_Grade.x * v * 3));
                return half4(c * (1 - _Grade.y), 1);
            }
            ENDCG
        }
    }
}
