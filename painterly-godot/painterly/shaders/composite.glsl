#[compute]
#version 450

// Final pass.
//  1. Base paint: q = mean(a) * I + mean(b), the guided-filtered (detail-free) colour.
//  2. Detail: DoG = G(sigma1) - G(sigma2) of the original luminance.
//     DoG > 0 => a light detail (glints, foam, lit edges); DoG < 0 => a dark detail (cracks, crevices).
//  3. Each mask brings the ORIGINAL pixel back over the base, but only in its own direction:
//     light details can only brighten the paint, dark details can only darken it.

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;

layout(rgba16f, set = 0, binding = 0) uniform restrict image2D color_image;
layout(rgba16f, set = 0, binding = 1) uniform restrict readonly image2D coef_a; // mean a.rgb
layout(rgba16f, set = 0, binding = 2) uniform restrict readonly image2D coef_b; // mean b.rgb
layout(rgba16f, set = 0, binding = 3) uniform restrict readonly image2D dog_image; // (g1, g2)

layout(push_constant, std430) uniform Params {
	vec2 size;
	float threshold;
	float softness;
	float light_strength;
	float dark_strength;
	float ink;
	float saturation;
	float view_mode;
	float pad0;
	float pad1;
	float pad2;
} params;

vec3 compress(vec3 c) {
	c = max(c, vec3(0.0));
	return c / (1.0 + c);
}

vec3 expand(vec3 c) {
	c = clamp(c, vec3(0.0), vec3(0.996));
	return c / (1.0 - c);
}

float luma(vec3 c) {
	return dot(c, vec3(0.2126, 0.7152, 0.0722));
}

void main() {
	ivec2 uv = ivec2(gl_GlobalInvocationID.xy);
	if (uv.x >= int(params.size.x) || uv.y >= int(params.size.y)) {
		return;
	}
	vec4 src = imageLoad(color_image, uv);
	int mode = int(params.view_mode + 0.5);
	if (mode == 3) {
		return; // Original: leave the frame untouched.
	}

	vec3 orig = compress(src.rgb);
	float I = luma(orig);

	vec3 base = imageLoad(coef_a, uv).rgb * I + imageLoad(coef_b, uv).rgb;
	base = clamp(base, vec3(0.0), vec3(1.0));
	float base_l = luma(base);
	base = max(mix(vec3(base_l), base, params.saturation), vec3(0.0));

	vec2 g = imageLoad(dog_image, uv).rg;
	float dog = g.r - g.g;
	float light = smoothstep(params.threshold, params.threshold + params.softness, dog) * params.light_strength;
	float dark = smoothstep(params.threshold, params.threshold + params.softness, -dog) * params.dark_strength;

	vec3 result = base;
	result = mix(result, max(result, orig), light);
	result = mix(result, min(result, orig), dark);
	result *= 1.0 - dark * params.ink;

	if (mode == 1) {
		result = base;
	} else if (mode == 2) {
		// Detail mask: white = light details, black = dark details, grey = neither.
		result = vec3(0.5 + 0.5 * light - 0.5 * dark);
	}

	imageStore(color_image, uv, vec4(expand(result), src.a));
}
