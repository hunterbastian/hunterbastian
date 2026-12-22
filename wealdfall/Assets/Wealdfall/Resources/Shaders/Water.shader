// Black water: mostly sky, a little of what lies beneath.
Shader "Wealdfall/Water"
{
    SubShader
    {
        Tags { "Queue"="Transparent" "RenderType"="Transparent" }
        Pass
        {
            Tags { "LightMode"="ForwardBase" }
            Blend SrcAlpha OneMinusSrcAlpha ZWrite Off
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #pragma target 3.0
            #include "Weald.cginc"
            struct v2f { float4 pos : SV_POSITION; float3 wp : TEXCOORD0; };
            v2f vert (appdata_base v) { v2f o; o.pos = UnityObjectToClipPos(v.vertex); o.wp = mul(unity_ObjectToWorld, v.vertex).xyz; return o; }
            half4 frag (v2f i) : SV_Target
            {
                float2 p = i.wp.xz; float t = _Time.y;
                float a = tex2D(_WealdDetail, p * .018 + t * .006).r - tex2D(_WealdDetail, p * .023 - t * .005).r;
                float b = tex2D(_WealdDetail, p.yx * .061 + t * .012).r - tex2D(_WealdDetail, p * .055 - t * .014).a;
                float3 n = normalize(float3(a * .5 + b * .25, 1, b * .5 - a * .25)), v = normalize(_WorldSpaceCameraPos - i.wp);
                half f = .04 + .96 * pow(1 - saturate(dot(n, v)), 4);
                float3 r = reflect(-v, n); r.y = abs(r.y);
                half3 sky = lerp(_SkyHaze.rgb, _AmbSky.rgb, saturate(r.y * 1.4));
                half3 c = lerp(half3(.006, .012, .012), sky, f) + _LightColor0.rgb * pow(saturate(dot(r, _WorldSpaceLightPos0.xyz)), 220) * 3;
                return half4(Mist(c, i.wp), saturate(.72 + f));
            }
            ENDCG
        }
    }
}
