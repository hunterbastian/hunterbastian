#[compute]
#version 450

// Pass 1 of the guided filter.
// Packs the per-pixel terms the filter needs so they can be box-blurred together:
//   out_a = (p.rgb, I)        p = colour to filter, I = luminance guide
//   out_b = (I * p.rgb, I*I)
// Colour is compressed out of HDR first so epsilon behaves the same in shadows and highlights.

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;

layout(rgba16f, set = 0, binding = 0) uniform restrict readonly image2D color_image;
layout(rgba16f, set = 0, binding = 1) uniform restrict writeonly image2D out_a;
layout(rgba16f, set = 0, binding = 2) uniform restrict writeonly image2D out_b;

layout(push_constant, std430) uniform Params {
	vec2 size;
	vec2 pad;
} params;

vec3 compress(vec3 c) {
	c = max(c, vec3(0.0));
	return c / (1.0 + c);
}

float luma(vec3 c) {
	return dot(c, vec3(0.2126, 0.7152, 0.0722));
}

void main() {
	ivec2 uv = ivec2(gl_GlobalInvocationID.xy);
	if (uv.x >= int(params.size.x) || uv.y >= int(params.size.y)) {
		return;
	}
	vec3 p = compress(imageLoad(color_image, uv).rgb);
	float I = luma(p);
	imageStore(out_a, uv, vec4(p, I));
	imageStore(out_b, uv, vec4(p * I, I * I));
}
