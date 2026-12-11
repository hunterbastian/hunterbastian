#[compute]
#version 450

// Guided filter, linear coefficients (He et al. 2010, grey guide / colour input).
// Inside each window the output is modelled as q = a * I + b.
//   a = cov(I, p) / (var(I) + eps)
//   b = mean(p) - a * mean(I)
// Large eps => flat colour (a -> 0). Strong luminance edges keep a high variance, so they survive.

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;

layout(rgba16f, set = 0, binding = 0) uniform restrict readonly image2D mean_a; // mean p.rgb, mean I
layout(rgba16f, set = 0, binding = 1) uniform restrict readonly image2D mean_b; // mean Ip.rgb, mean II
layout(rgba16f, set = 0, binding = 2) uniform restrict writeonly image2D out_a; // a.rgb
layout(rgba16f, set = 0, binding = 3) uniform restrict writeonly image2D out_b; // b.rgb

layout(push_constant, std430) uniform Params {
	vec2 size;
	float epsilon;
	float pad;
} params;

void main() {
	ivec2 uv = ivec2(gl_GlobalInvocationID.xy);
	if (uv.x >= int(params.size.x) || uv.y >= int(params.size.y)) {
		return;
	}
	vec4 ma = imageLoad(mean_a, uv);
	vec4 mb = imageLoad(mean_b, uv);
	vec3 mean_p = ma.rgb;
	float mean_I = ma.a;
	vec3 mean_Ip = mb.rgb;
	float mean_II = mb.a;

	float var_I = max(mean_II - mean_I * mean_I, 0.0);
	vec3 cov_Ip = mean_Ip - mean_I * mean_p;
	vec3 a = cov_Ip / (var_I + params.epsilon);
	vec3 b = mean_p - a * mean_I;

	imageStore(out_a, uv, vec4(a, 1.0));
	imageStore(out_b, uv, vec4(b, 1.0));
}
