// Teal sea with foam where it meets the rock.
// Inputs: WorldPos (absolute, cm), Shore (UV0; x = depth or distance to land, whichever is smaller, / 16 m, baked into the mesh), Seconds, Dist (cm to camera).
// Returns base colour in rgb, roughness in a.

struct FSeaColor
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
};
FSeaColor H;

float2 p = WorldPos.xy * 0.01;
float Depth = Shore.x * 16.0;
float3 Color = lerp(float3(0.06, 0.50, 0.47), float3(0.02, 0.20, 0.24), smoothstep(0.0, 9.0, Depth));
float Foam = saturate((1.0 - smoothstep(0.0, 1.8, Depth)) * (0.6 + smoothstep(0.45, 0.7, H.Noise(p * 1.3 + Seconds * 0.4))));
Color = lerp(Color, float3(0.88, 0.92, 0.92), Foam);
float Far = smoothstep(2500.0, 22000.0, Dist);
return float4(Color, lerp(lerp(0.06, 0.22, Far), 0.8, Foam));
