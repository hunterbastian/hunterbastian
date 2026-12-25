#[compute]
#version 450

// Two Gaussians of the luminance in one separable pass, for the Difference of Gaussians.
// mode 0 (horizontal): reads the scene colour, converts to compressed luminance.
// mode 1 (vertical):   reads the (g1, g2) pair written by mode 0.
// Output: r = Gaussian(sigma1), g = Gaussian(sigma2), sigma2 > sigma1.

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;

layout(rgba16f, set = 0, binding = 0) uniform restrict readonly image2D in_image;
layout(rgba16f, set = 0, binding = 1) uniform restrict writeonly image2D out_image;

layout(push_constant, std430) uniform Params {
	vec2 size;
	vec2 dir;
	float sigma1;
	float sigma2;
	float mode;
	float pad;
} params;

float luma(vec3 c) {
	c = max(c, vec3(0.0));
	c = c / (1.0 + c);
	return dot(c, vec3(0.2126, 0.7152, 0.0722));
}

vec2 fetch(ivec2 p) {
	vec4 t = imageLoad(in_image, p);
	if (params.mode < 0.5) {
		float l = luma(t.rgb);
		return vec2(l, l);
	}
	return t.rg;
}

void main() {
	ivec2 uv = ivec2(gl_GlobalInvocationID.xy);
	ivec2 size = ivec2(params.size);
	if (uv.x >= size.x || uv.y >= size.y) {
		return;
	}
	ivec2 dir = ivec2(params.dir);
	int r = int(ceil(params.sigma2 * 3.0));
	float k1 = -0.5 / (params.sigma1 * params.sigma1);
	float k2 = -0.5 / (params.sigma2 * params.sigma2);
	vec2 sum = vec2(0.0);
	vec2 wsum = vec2(0.0);
	for (int i = -r; i <= r; i++) {
		ivec2 p = clamp(uv + dir * i, ivec2(0), size - 1);
		vec2 v = fetch(p);
		float x2 = float(i * i);
		vec2 w = vec2(exp(x2 * k1), exp(x2 * k2));
		sum += v * w;
		wsum += w;
	}
	imageStore(out_image, uv, vec4(sum / wsum, 0.0, 1.0));
}
