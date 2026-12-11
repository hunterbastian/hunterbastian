#[compute]
#version 450

// Separable box blur over two images at once (horizontal or vertical, set by params.dir).
// The guided filter is built entirely from box means, so this pass runs four times a frame.

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;

layout(rgba16f, set = 0, binding = 0) uniform restrict readonly image2D in_a;
layout(rgba16f, set = 0, binding = 1) uniform restrict readonly image2D in_b;
layout(rgba16f, set = 0, binding = 2) uniform restrict writeonly image2D out_a;
layout(rgba16f, set = 0, binding = 3) uniform restrict writeonly image2D out_b;

layout(push_constant, std430) uniform Params {
	vec2 size;
	vec2 dir;
	float radius;
	float pad0;
	float pad1;
	float pad2;
} params;

void main() {
	ivec2 uv = ivec2(gl_GlobalInvocationID.xy);
	ivec2 size = ivec2(params.size);
	if (uv.x >= size.x || uv.y >= size.y) {
		return;
	}
	ivec2 dir = ivec2(params.dir);
	int r = int(params.radius);
	vec4 sum_a = vec4(0.0);
	vec4 sum_b = vec4(0.0);
	for (int i = -r; i <= r; i++) {
		ivec2 p = clamp(uv + dir * i, ivec2(0), size - 1);
		sum_a += imageLoad(in_a, p);
		sum_b += imageLoad(in_b, p);
	}
	float inv = 1.0 / float(2 * r + 1);
	imageStore(out_a, uv, sum_a * inv);
	imageStore(out_b, uv, sum_b * inv);
}
