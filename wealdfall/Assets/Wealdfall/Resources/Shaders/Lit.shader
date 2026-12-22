// Every solid thing. Vertex colour gives the tint (alpha = rune-glow); uv.x says what it is made of.
Shader "Wealdfall/Lit"
{
    Properties { _Flash ("Hit flash", Range(0,1)) = 0 }
    SubShader
    {
        Tags { "RenderType"="Opaque" "Queue"="Geometry" }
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
            half _Flash;
            struct v2f { float4 pos : SV_POSITION; float4 col : COLOR; float3 n : TEXCOORD0; float3 wp : TEXCOORD1; float4 op : TEXCOORD2; float3 on : TEXCOORD3; SHADOW_COORDS(4) };
            v2f vert (appdata_full v)
            {
                v2f o; UNITY_INITIALIZE_OUTPUT(v2f, o);
                o.pos = UnityObjectToClipPos(v.vertex); o.wp = mul(unity_ObjectToWorld, v.vertex).xyz; o.n = UnityObjectToWorldNormal(v.normal);
                float k = length(float3(unity_ObjectToWorld[0].x, unity_ObjectToWorld[1].x, unity_ObjectToWorld[2].x));
                o.op = float4(v.vertex.xyz * max(k, .4), v.texcoord.x); o.on = v.normal; o.col = v.color;
                TRANSFER_SHADOW(o)
                return o;
            }
            half4 frag (v2f i) : SV_Target
            {
                float3 n = normalize(i.n);
                Skin s = Surface(ToLinear(i.col.rgb), i.op.xyz, normalize(i.on), i.op.w);
                n = Bump(i.wp, n, s.height);
                UNITY_LIGHT_ATTENUATION(shadow, i, i.wp);
                half3 c = Shade(s, i.wp, n, shadow);
                c = lerp(c, half3(1, .55, .3), _Flash * .55);
                half glow = i.col.a;
                c = lerp(c, ToLinear(i.col.rgb) * 2.6, glow);
                c = Mist(c, i.wp);
                return half4(c, 1);
            }
            ENDCG
        }
        Pass
        {
            Tags { "LightMode"="ShadowCaster" }
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #pragma multi_compile_shadowcaster
            #include "UnityCG.cginc"
            struct v2f { V2F_SHADOW_CASTER; };
            v2f vert (appdata_base v) { v2f o; TRANSFER_SHADOW_CASTER_NORMALOFFSET(o) return o; }
            float4 frag (v2f i) : SV_Target { SHADOW_CASTER_FRAGMENT(i) }
            ENDCG
        }
    }
}
