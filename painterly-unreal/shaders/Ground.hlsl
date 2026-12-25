// Grass on the flats, layered cracked rock on the slopes, dark wet rock at the waterline.
// Inputs: WorldPos (absolute, cm), VertexNormal (world). Returns base colour in rgb, roughness in a.

struct FGround
{
	float Hash(float3 p)
	{
		p = frac(p * 0.3183099 + 0.1);
		p *= 17.0;
		return frac(p.x * p.y * p.z * (p.x + p.y + p.z));
	}
	float Noise(float3 x)
	{
		float3 i = floor(x);
		float3 f = frac(x);
		f = f * f * (3.0 - 2.0 * f);
		return lerp(
			lerp(lerp(Hash(i), Hash(i + float3(1.0, 0.0, 0.0)), f.x), lerp(Hash(i + float3(0.0, 1.0, 0.0)), Hash(i + float3(1.0, 1.0, 0.0)), f.x), f.y),
			lerp(lerp(Hash(i + float3(0.0, 0.0, 1.0)), Hash(i + float3(1.0, 0.0, 1.0)), f.x), lerp(Hash(i + float3(0.0, 1.0, 1.0)), Hash(i + float3(1.0, 1.0, 1.0)), f.x), f.y), f.z);
	}
	float Fbm(float3 p)
	{
		float v = 0.0;
		float a = 0.5;
		for (int i = 0; i < 4; i++)
		{
			v += a * Noise(p);
			p = p * 2.03 + float3(1.7, 9.2, 3.1);
			a *= 0.5;
		}
		return v;
	}
};
FGround H;

float3 wp = float3(WorldPos.x, WorldPos.z, WorldPos.y) * 0.01; // metres, y up
float Large = H.Fbm(wp * 0.035);
float Medium = H.Fbm(wp * 0.25);

float Strata = sin(wp.y * 1.7 + Medium * 6.0) * 0.5 + 0.5;
float3 Rock = lerp(float3(0.17, 0.15, 0.14), float3(0.42, 0.40, 0.37), smoothstep(0.25, 0.85, Strata * 0.6 + Medium * 0.6));
float Ridge = 1.0 - abs(H.Fbm(wp * float3(0.9, 0.5, 0.9) + float3(0.0, Medium * 2.0, 0.0)) * 2.0 - 1.0);
Rock = lerp(Rock, float3(0.07, 0.065, 0.06), smoothstep(0.955, 0.985, Ridge));
Rock *= 0.85 + 0.3 * H.Noise(wp * 3.0);

float3 Grass = lerp(float3(0.17, 0.24, 0.08), float3(0.45, 0.50, 0.17), smoothstep(0.3, 0.7, Large));
Grass = lerp(Grass, float3(0.55, 0.52, 0.25), smoothstep(0.55, 0.8, Medium) * 0.6);
Grass *= 0.65 + 0.7 * H.Fbm(wp * float3(3.5, 1.0, 3.5));
Grass = lerp(Grass, float3(0.12, 0.17, 0.056), smoothstep(0.5, 0.75, H.Fbm(wp * 0.5 + 7.0)) * 0.45);

float GrassMask = smoothstep(0.66, 0.76, normalize(VertexNormal).z + (Medium - 0.5) * 0.25);
float3 Color = lerp(Rock, Grass, GrassMask);
float Wet = 1.0 - smoothstep(0.6, 2.8 + Medium * 1.5, wp.y);
Color = lerp(Color, float3(0.08, 0.09, 0.08), Wet * 0.85);
return float4(Color, lerp(0.92, 0.35, Wet));
