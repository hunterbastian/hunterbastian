// Grass blades: wind, parting round feet, and sinking into the ground at the edge of the drawn ring.
// Vertex colour alpha is 0 at the root and 1 at the tip.
Shader "Wealdfall/Grass"
{
    SubShader
    {
        Tags { "RenderType"="Opaque" "Queue"="Geometry" }
        Cull Off
        Pass
        {
            Tags { "LightMode"="ForwardBase" }
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #pragma target 3.0
            #pragma multi_compile_fwdbase nolightmap nodirlightmap nodynlightmap novertexlight
            #pragma multi_compile _ WEALD_LOW
            #include "Weald.cginc"
            float4 _WealdEye;      // xyz centre of the ring, w its radius
            float4 _WealdTread[8]; // xyz foot, w radius
            float4 _WealdWind;     // xz direction, w strength
            struct v2f { float4 pos : SV_POSITION; float4 col : COLOR; float3 n : TEXCOORD0; float3 wp : TEXCOORD1; SHADOW_COORDS(2) };
            v2f vert (appdata_full v)
            {
                v2f o; UNITY_INITIALIZE_OUTPUT(v2f, o);
                float tip = v.color.a;
                float3 w = mul(unity_ObjectToWorld, v.vertex).xyz;
                float gust = sin(dot(w.xz, _WealdWind.xz) * .09 - _Time.y * 1.5) * .5 + .5;
                float2 sway = _WealdWind.xz * (.10 + gust * .34) * _WealdWind.w + sin(_Time.y * 2.6 + w.zx * .8) * .05;
                w.xz += sway * tip; w.y -= gust * .10 * tip;
                for (int i = 0; i < 8; i++)
                {
                    float2 d = w.xz - _WealdTread[i].xz; float r = max(_WealdTread[i].w, .001);
                    float k = saturate(1 - length(d) / r) * step(abs(w.y - _WealdTread[i].y), 2.5);
                    w.xz += normalize(d + .001) * k * r * .4 * tip; w.y -= k * .75 * tip;
                }
                w.y -= saturate((distance(w.xz, _WealdEye.xz) / max(_WealdEye.w, 1) - .72) / .28) * 1.5;
                v.vertex.xyz = mul(unity_WorldToObject, float4(w, 1)).xyz;
                o.pos = UnityObjectToClipPos(v.vertex); o.wp = w; o.n = UnityObjectToWorldNormal(v.normal); o.col = v.color;
                TRANSFER_SHADOW(o)
                return o;
            }
            half4 frag (v2f i) : SV_Target
            {
                float tip = i.col.a; float3 n = normalize(i.n);
                Skin s; s.albedo = ToLinear(i.col.rgb) * lerp(.35, 1.5, tip) * (.6 + .75 * tex2D(_WealdDetail, i.wp.xz * .021).a); s.height = 0; s.gloss = 20; s.shine = .05 * tip;
                UNITY_LIGHT_ATTENUATION(shadow, i, i.wp);
                half3 c = Shade(s, i.wp, n, shadow);
                // light through the blade when looking towards the sun
                half through = pow(saturate(dot(normalize(i.wp - _WorldSpaceCameraPos), _WorldSpaceLightPos0.xyz)), 3);
                c += s.albedo * _LightColor0.rgb * through * tip * shadow * .9;
                return half4(Mist(c, i.wp), 1);
            }
            ENDCG
        }
    }
}
