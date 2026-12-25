// World-space normal for the sea: long swells plus ripples that fade out with distance, so they never shimmer.
// Inputs: WorldPos (absolute, cm), Seconds, Dist (cm to camera).

struct FSeaNormal
{
	float Hash(float2 p)
	{
		return frac(sin(dot(p, float2(127.1, 311.7))) * 43758.5453);
	}
	float Noise(float2 p)
	{
		float2 i = floor(p);
		float2 f = frac(p);
		f = f * f * (3.0 - 2.0 * f);
		return lerp(lerp(Hash(i), Hash(i + float2(1.0, 0.0)), f.x), lerp(Hash(i + float2(0.0, 1.0)), Hash(i + float2(1.0, 1.0)), f.x), f.y);
	}
	float Height(float2 p, float t, float Fade)
	{
		float Swell = (sin(dot(p, float2(0.80, 0.60)) * 0.13 + t * 0.9) * 0.55
			+ sin(dot(p, float2(-0.45, 0.89)) * 0.21 + t * 1.2) * 0.30
			+ sin(dot(p, float2(0.96, -0.28)) * 0.37 + t * 1.7) * 0.15) * 0.45;
		float Ripple = (Noise(p * 0.22 + float2(t * 0.12, t * 0.07))
			+ 0.5 * Noise(p * 0.55 + float2(-t * 0.15, t * 0.1))
			+ 0.25 * Noise(p * 1.3 + float2(-t * 0.25, t * 0.2))) * 0.35;
		return Swell + Ripple * Fade;
	}
};
FSeaNormal H;

float2 p = WorldPos.xy * 0.01;
float Fade = 1.0 - smoothstep(2500.0, 22000.0, Dist);
float e = 0.3;
float h0 = H.Height(p, Seconds, Fade);
float hx = H.Height(p + float2(e, 0.0), Seconds, Fade);
float hy = H.Height(p + float2(0.0, e), Seconds, Fade);
return normalize(float3(h0 - hx, h0 - hy, e));
