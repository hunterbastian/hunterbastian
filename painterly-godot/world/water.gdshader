shader_type spatial;
render_mode depth_draw_always, specular_schlick_ggx;
// Teal sea: long swells, small ripples for sharp sun glints, foam where it meets the rocks.

uniform vec3 deep_color : source_color = vec3(0.02, 0.20, 0.24);
uniform vec3 shallow_color : source_color = vec3(0.06, 0.50, 0.47);
uniform vec3 foam_color : source_color = vec3(0.88, 0.92, 0.92);
uniform float wave_height = 0.45;
uniform float ripple_strength = 0.35;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;

varying vec3 world_pos;

float swell(vec2 p, float t) {
	float h = 0.0;
	h += sin(dot(p, vec2(0.80, 0.60)) * 0.13 + t * 0.9) * 0.55;
	h += sin(dot(p, vec2(-0.45, 0.89)) * 0.21 + t * 1.2) * 0.30;
	h += sin(dot(p, vec2(0.96, -0.28)) * 0.37 + t * 1.7) * 0.15;
	return h * wave_height;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float ripples(vec2 p, float t) {
	float v = vnoise(p * 0.22 + vec2(t * 0.12, t * 0.07));
	v += 0.5 * vnoise(p * 0.55 - vec2(t * 0.15, -t * 0.1));
	v += 0.25 * vnoise(p * 1.3 + vec2(-t * 0.25, t * 0.2));
	return v * ripple_strength;
}

float surface(vec2 p, float t, float ripple_fade) {
	return swell(p, t) + ripples(p, t) * ripple_fade;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += swell(world_pos.xz, TIME);
	world_pos.y += swell(world_pos.xz, TIME);
}

void fragment() {
	// Ripples fade out with distance so they never shimmer into sub-pixel noise.
	float fade = 1.0 - smoothstep(25.0, 220.0, length(VERTEX));
	float e = 0.3;
	vec2 p = world_pos.xz;
	float h = surface(p, TIME, fade);
	vec3 n = normalize(vec3(h - surface(p + vec2(e, 0.0), TIME, fade), e, h - surface(p + vec2(0.0, e), TIME, fade)));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);

	// How much water is between the surface and whatever is under it.
	float raw_depth = texture(depth_texture, SCREEN_UV).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw_depth, 1.0);
	behind.xyz /= behind.w;
	float thickness = max(-behind.z - (-VERTEX.z), 0.0);

	vec3 col = mix(shallow_color, deep_color, smoothstep(0.0, 9.0, thickness));
	float foam_edge = 1.0 - smoothstep(0.0, 1.8, thickness);
	float foam_break = smoothstep(0.45, 0.7, vnoise(p * 1.3 + TIME * 0.4));
	float foam = clamp(foam_edge * (0.6 + foam_break), 0.0, 1.0);
	col = mix(col, foam_color, foam);

	ALBEDO = col;
	ROUGHNESS = mix(mix(0.05, 0.2, 1.0 - fade), 0.8, foam);
	SPECULAR = 0.35;
	ALPHA = 1.0;
}
