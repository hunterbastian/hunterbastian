"""Syntax- and type-checks every shader pass with glslangValidator, using small stand-ins for Unity's include files.
Catches typos, wrong types and undeclared names. It is not Unity's own compiler. Usage: python3 check.py"""
import os, re, subprocess, sys, tempfile
here = os.path.dirname(os.path.abspath(__file__)); shaders = os.path.join(here, '../../Assets/Wealdfall/Resources/Shaders')
UNITY = '''
#define fixed half
#define fixed3 half3
#define fixed4 half4
#define sampler2D Texture2D
SamplerState _ss;
#define tex2D(t, u) t.Sample(_ss, u)
#define tex2Dlod(t, u) t.SampleLevel(_ss, (u).xy, (u).w)
cbuffer U { float4x4 unity_ObjectToWorld, unity_WorldToObject, UNITY_MATRIX_VP; float4 _WorldSpaceLightPos0, _LightColor0, _Time, _ZBufferParams, _ScreenParams, _ProjectionParams; float3 _WorldSpaceCameraPos; };
struct appdata_base { float4 vertex : POSITION; float3 normal : NORMAL; float4 texcoord : TEXCOORD0; };
struct appdata_full { float4 vertex : POSITION; float4 tangent : TANGENT; float3 normal : NORMAL; float4 texcoord : TEXCOORD0; float4 texcoord1 : TEXCOORD1; float4 texcoord2 : TEXCOORD2; float4 texcoord3 : TEXCOORD3; float4 color : COLOR; };
struct appdata_img { float4 vertex : POSITION; float2 texcoord : TEXCOORD0; };
struct v2f_img { float4 pos : SV_POSITION; float2 uv : TEXCOORD0; };
float4 UnityObjectToClipPos (float3 p) { return mul(UNITY_MATRIX_VP, mul(unity_ObjectToWorld, float4(p, 1))); }
float4 UnityObjectToClipPos (float4 p) { return UnityObjectToClipPos(p.xyz); }
float4 UnityWorldToClipPos (float3 p) { return mul(UNITY_MATRIX_VP, float4(p, 1)); }
float3 UnityObjectToWorldNormal (float3 n) { return normalize(mul(n, (float3x3)unity_WorldToObject)); }
half3 GammaToLinearSpace (half3 c) { return c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878); }
float LinearEyeDepth (float z) { return 1.0 / (_ZBufferParams.z * z + _ZBufferParams.w); }
v2f_img vert_img (appdata_img v) { v2f_img o; o.pos = UnityObjectToClipPos(v.vertex); o.uv = v.texcoord; return o; }
#define UNITY_INITIALIZE_OUTPUT(T, o) o = (T)0
#define UNITY_DECLARE_DEPTH_TEXTURE(t) Texture2D t
#define SAMPLE_DEPTH_TEXTURE_LOD(t, u) t.SampleLevel(_ss, (u).xy, 0).r
#define SHADOW_COORDS(i) float4 _ShadowCoord : TEXCOORD##i;
#define TRANSFER_SHADOW(o) o._ShadowCoord = o.pos;
#define UNITY_LIGHT_ATTENUATION(d, i, p) half d = saturate(i._ShadowCoord.x + (p).x)
#define V2F_SHADOW_CASTER float4 pos : SV_POSITION
#define TRANSFER_SHADOW_CASTER_NORMALOFFSET(o) o.pos = UnityObjectToClipPos(v.vertex);
#define SHADOW_CASTER_FRAGMENT(i) return 0;
'''
bad = n = 0
for f in sorted(os.listdir(shaders)):
    if not f.endswith('.shader'): continue
    src = re.sub(r'//[^\n]*', '', open(os.path.join(shaders, f)).read()); shared = '\n'.join(re.findall(r'CGINCLUDE(.*?)ENDCG', src, re.S)); weald = open(os.path.join(shaders, 'Weald.cginc')).read()
    if src.count('{') != src.count('}'): print('FAIL', f, 'unbalanced braces'); bad += 1
    for k, p in enumerate(re.findall(r'CGPROGRAM(.*?)ENDCG', src, re.S)):
        body = (shared + p).replace('#include "Weald.cginc"', weald); body = UNITY + re.sub(r'#(include|pragma)[^\n]*', '', body)
        for stage in ('vert', 'frag'):
            entry = re.search(r'#pragma %s\w* (\w+)' % {'vert': 'vertex', 'frag': 'fragment'}[stage], p).group(1)
            for flags in ([], ['-DWEALD_LOW'], ['-DUNITY_UV_STARTS_AT_TOP=1']):
                t = tempfile.NamedTemporaryFile('w', suffix='.hlsl', delete=False); t.write(body); t.close()
                r = subprocess.run(['glslangValidator', '-D', '-V', '-S', stage, '-e', entry, '--auto-map-bindings', '--auto-map-locations', *flags, '-o', os.devnull, t.name], capture_output=True, text=True); n += 1
                if r.returncode: bad += 1; print('FAIL', f, 'pass', k, stage, flags, '\n   ', '\n    '.join([l for l in r.stdout.splitlines() if 'ERROR' in l][:4]))
                os.unlink(t.name)
print(f'{n - bad} of {n} shader stages compile'); sys.exit(bad > 0)
