shader_type sky;
// Soft overcast gradient with a few streaky clouds and a low hazy sun.

uniform vec3 zenith : source_color = vec3(0.44, 0.52, 0.62);
uniform vec3 horizon : source_color = vec3(0.80, 0.80, 0.77);
uniform vec3 cloud_light : source_color = vec3(0.86, 0.86, 0.84);
uniform vec3 cloud_shade : source_color = vec3(0.50, 0.53, 0.58);
uniform float cloud_cover : hint_range(0.0, 1.0) = 0.55;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * vnoise(p);
		p = p * 2.1 + vec2(3.1, 1.7);
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 d = EYEDIR;
	float up = clamp(d.y, -1.0, 1.0);
	vec3 col = mix(horizon, zenith, pow(max(up, 0.0), 0.6));

	if (up > 0.0) {
		vec2 uv = d.xz / (up + 0.08);
		uv *= vec2(0.35, 1.2); // stretch into streaks
		float n = fbm(uv * 0.9);
		float c = smoothstep(1.0 - cloud_cover, 1.0 - cloud_cover + 0.25, n);
		float shade = smoothstep(0.3, 0.8, fbm(uv * 0.9 + vec2(0.15, 0.4)));
		col = mix(col, mix(cloud_shade, cloud_light, shade), c * smoothstep(0.0, 0.12, up));
	} else {
		col = mix(horizon, horizon * 0.85, smoothstep(0.0, -0.3, up));
	}

	if (LIGHT0_ENABLED) {
		float s = max(dot(d, LIGHT0_DIRECTION), 0.0);
		col += LIGHT0_COLOR * (smoothstep(0.9993, 0.9996, s) * 3.0 + pow(s, 48.0) * 0.12);
	}
	COLOR = col;
}
