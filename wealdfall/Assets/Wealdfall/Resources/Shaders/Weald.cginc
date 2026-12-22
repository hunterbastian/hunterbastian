// Shared look of Wealdfall: gritty procedural surfaces, storm light, valley mist and lamplight.
#ifndef WEALD_INCLUDED
#define WEALD_INCLUDED
#include "UnityCG.cginc"
#include "Lighting.cginc"
#include "AutoLight.cginc"

sampler2D _WealdDetail;            // r grain, g cracks/scales, b streaks, a blotches
float4 _AmbSky, _AmbSide, _AmbGround, _SkyHaze, _SkySun, _SkySunDir;
float4 _WealdFog;                  // x density, y mist amount, z mist top height, w sun bleed
float4 _WealdLamp[6];              // xyz position, w reach (0 = off)
float4 _WealdLampTint[6];

half3 ToLinear (half3 c)
{
    #ifdef UNITY_COLORSPACE_GAMMA
    return c;
    #else
    return GammaToLinearSpace(c);
    #endif
}

float4 Detail (float3 p, float3 n, float s)
{
    #ifdef WEALD_LOW
    float3 a = abs(n);
    float2 uv = a.y > max(a.x, a.z) ? p.xz : (a.x > a.z ? p.yz : p.xy);
    return tex2D(_WealdDetail, uv * s);
    #else
    float3 w = n * n; w *= w; w /= (w.x + w.y + w.z + 1e-4);
    return tex2D(_WealdDetail, p.yz * s) * w.x + tex2D(_WealdDetail, p.xz * s) * w.y + tex2D(_WealdDetail, p.xy * s) * w.z;
    #endif
}

struct Skin { half3 albedo; half height; half gloss; half shine; };

// kind: 0 wood, 1 stone, 2 metal, 3 hide, 4 cloth, 5 earth and leaf, 6 mountain
Skin Surface (half3 c, float3 p, float3 n, float kind)
{
    Skin s; s.gloss = 12; s.shine = .06;
    float4 d, b;
    if (kind < .5) { d = Detail(p, n, .32); b = Detail(p, n, .07); s.albedo = c * (.42 + 1.05 * d.b) * (.62 + .7 * b.a); s.height = d.b * .6; s.shine = .10; s.gloss = 18; }
    else if (kind < 1.5) { d = Detail(p, n, .16); b = Detail(p, n, .035); half crack = smoothstep(.02, .22, d.g); s.albedo = c * (.45 + .95 * d.r) * (.35 + .65 * crack) * (.6 + .75 * b.a); s.height = d.r * .7 + crack * .8; s.shine = .10; s.gloss = 14; }
    else if (kind < 2.5) { d = Detail(p, n, .45); b = Detail(p, n, .13); half rust = smoothstep(.46, .66, b.a) * smoothstep(.3, .6, d.r); s.albedo = lerp(c * (.55 + .8 * d.r), half3(.105, .046, .022) * (.5 + d.r), rust * .75); s.height = d.r * .35; s.shine = lerp(.42, .06, rust); s.gloss = 42; }
    else if (kind < 3.5) { d = Detail(p, n, .19); b = Detail(p, n, .045); half scale = smoothstep(.0, .3, d.g); s.albedo = c * (.32 + .8 * scale) * (.55 + .9 * b.a) * (.75 + .5 * d.r); s.height = scale * 1.3 + d.r * .3; s.shine = .13; s.gloss = 20; }
    else if (kind < 4.5) { d = Detail(p, n, .5); b = Detail(p, n, .09); s.albedo = c * (.6 + .7 * d.r) * (.45 + .95 * b.a); s.height = d.r * .3; s.shine = .02; }
    else if (kind < 5.5) { d = Detail(p, n, .21); b = Detail(p, n, .021); s.albedo = c * (.5 + .9 * d.r) * (.6 + .75 * b.a); s.height = d.r * .8; s.shine = .03; }
    else { d = Detail(p, n, .021); b = Detail(p, n, .0052); half crag = smoothstep(.0, .35, d.g); s.albedo = c * (.5 + .8 * d.r) * (.55 + .45 * crag) * (.6 + .75 * b.a); s.height = (d.r * 1.2 + crag * .7 + b.r * 2) * 14; s.shine = .04; }
    return s;
}

// Bump from a height value alone, using screen derivatives, so no mesh needs texture coordinates.
float3 Bump (float3 wp, float3 n, float h)
{
    #ifdef WEALD_LOW
    return n;
    #else
    float3 px = ddx(wp), py = ddy(wp);
    float3 r1 = cross(py, n), r2 = cross(n, px);
    float det = dot(px, r1);
    float3 g = (ddx(h) * r1 + ddy(h) * r2) * sign(det);
    float3 b = abs(det) * n - g * .045;
    return dot(b, b) > 1e-20 ? normalize(b) : n;
    #endif
}

half3 Ambient (float3 n) { return n.y > 0 ? lerp(_AmbSide.rgb, _AmbSky.rgb, n.y) : lerp(_AmbSide.rgb, _AmbGround.rgb, -n.y); }

half3 Lamps (float3 wp, float3 n)
{
    half3 sum = 0;
    #ifdef WEALD_LOW
    for (int i = 0; i < 2; i++)
    #else
    for (int i = 0; i < 6; i++)
    #endif
    {
        float3 d = _WealdLamp[i].xyz - wp; float r = _WealdLamp[i].w + 1e-3, l = length(d), k = saturate(1 - l / r);
        sum += _WealdLampTint[i].rgb * (k * k * saturate(dot(n, d / (l + .01)) * .75 + .25)) * step(.01, _WealdLamp[i].w);
    }
    return sum;
}

// Distance haze, thicker mist lying in the low ground, and sun bleeding through both.
half3 Mist (half3 c, float3 wp)
{
    float3 v = wp - _WorldSpaceCameraPos; float dist = length(v); v /= dist;
    float f = dist * _WealdFog.x; f = 1 - exp(-f * f);
    float low = saturate((_WealdFog.z - wp.y) / 16) * _WealdFog.y * saturate((dist - 25) / 170);
    f = saturate(f + low * (1 - f));
    float s = saturate(dot(v, _SkySunDir.xyz)); s = s * s; s *= s;
    return lerp(c, _SkyHaze.rgb + _SkySun.rgb * s * _WealdFog.w, f);
}

half3 Shade (Skin s, float3 wp, float3 n, half shadow)
{
    float3 view = normalize(_WorldSpaceCameraPos - wp), sun = _WorldSpaceLightPos0.xyz;
    half ndl = saturate(dot(n, sun));
    half3 c = s.albedo * (_LightColor0.rgb * ndl * shadow + Ambient(n) + Lamps(wp, n));
    half spec = pow(saturate(dot(n, normalize(view + sun))), s.gloss) * s.shine;
    half rim = pow(1 - saturate(dot(n, view)), 4) * saturate(n.y * .5 + .6);
    c += (spec * ndl * shadow * _LightColor0.rgb) + rim * _AmbSky.rgb * (.10 + s.shine * .5);
    return c;
}
#endif
