// Painterly post-process, as the body of one Unreal "Custom" material node.
//
//  1. Base paint: a guided filter. Over a disc of samples around the pixel it fits colour = a * luminance + b.
//     Low-contrast texture gives a = 0 (flat paint); strong edges give a = 1 (left alone).
//  2. Detail: a Difference of Gaussians of the luminance finds small light and dark marks.
//  3. Those marks put the original pixel back: light ones may only brighten the paint, dark ones only darken it.
//
// Runs after tonemapping, so every value here is a plain 0..1 display colour.
// Inputs: SceneTexture, InvSize, BrushSize, Flatness, DetailSize, DetailThreshold, LightDetail, DarkDetail, Ink,
//         Saturation, DebugView (0 painted, 1 paint only, 2 detail mask, 3 original)

struct FPaint
{
	float3 Tap(float2 uv)
	{
		return SceneTextureLookup(ClampSceneTextureUV(ViewportUVToSceneTextureUV(uv, 14), 14), 14, true).rgb;
	}
	float Luma(float3 c)
	{
		return dot(c, float3(0.2126, 0.7152, 0.0722));
	}
};
FPaint H;

float2 UV = GetViewportUV(Parameters);
float3 Orig = H.Tap(UV);
float I = H.Luma(Orig);
float ResScale = 1.0 / (InvSize.y * 1080.0); // sizes are authored in pixels at 1080p

// --- Base paint ---
const int SAMPLES = 56;
float Radius = max(BrushSize * 1.7 * ResScale, 1.0);
float3 MeanP = float3(0.0, 0.0, 0.0);
float3 MeanIP = float3(0.0, 0.0, 0.0);
float MeanI = 0.0;
float MeanII = 0.0;
for (int s = 0; s < SAMPLES; s++)
{
	// Sunflower spiral: covers the disc evenly with far fewer taps than a full square window.
	float Dist = Radius * sqrt((float(s) + 0.5) / float(SAMPLES));
	float Angle = float(s) * 2.399963;
	float3 P = H.Tap(UV + float2(cos(Angle), sin(Angle)) * Dist * InvSize.xy);
	float L = H.Luma(P);
	MeanP += P;
	MeanIP += P * L;
	MeanI += L;
	MeanII += L * L;
}
MeanP /= float(SAMPLES);
MeanIP /= float(SAMPLES);
MeanI /= float(SAMPLES);
MeanII /= float(SAMPLES);
float VarI = max(MeanII - MeanI * MeanI, 0.0);
float3 A = (MeanIP - MeanI * MeanP) / (VarI + max(Flatness, 0.00001));
float3 Base = saturate(MeanP + A * (I - MeanI));
Base = saturate(lerp(float3(1.0, 1.0, 1.0) * H.Luma(Base), Base, Saturation));

// --- Detail ---
float Sigma1 = max(DetailSize * ResScale, 0.4);
float Sigma2 = Sigma1 * 1.8;
float Step = max(Sigma2 * 0.5, 1.0); // 9 x 9 taps always reach about two sigma
float G1 = 0.0;
float G2 = 0.0;
float W1 = 0.0;
float W2 = 0.0;
for (int y = -4; y <= 4; y++)
{
	for (int x = -4; x <= 4; x++)
	{
		float2 Offset = float2(float(x), float(y)) * Step;
		float D2 = dot(Offset, Offset);
		float Lum = H.Luma(H.Tap(UV + Offset * InvSize.xy));
		float K1 = exp(-0.5 * D2 / (Sigma1 * Sigma1));
		float K2 = exp(-0.5 * D2 / (Sigma2 * Sigma2));
		G1 += Lum * K1;
		G2 += Lum * K2;
		W1 += K1;
		W2 += K2;
	}
}
float DoG = G1 / W1 - G2 / W2;
float Light = smoothstep(DetailThreshold, DetailThreshold * 3.0 + 0.0001, DoG) * LightDetail;
float Dark = smoothstep(DetailThreshold, DetailThreshold * 3.0 + 0.0001, -DoG) * DarkDetail;

// --- Put it together ---
float3 Result = lerp(Base, max(Base, Orig), Light);
Result = lerp(Result, min(Result, Orig), Dark);
Result *= 1.0 - Dark * Ink;

if (DebugView > 2.5) { Result = Orig; }
else if (DebugView > 1.5) { Result = float3(1.0, 1.0, 1.0) * (0.5 + 0.5 * Light - 0.5 * Dark); }
else if (DebugView > 0.5) { Result = Base; }
return Result;
