shader_type spatial;
// Grass on the flats, layered rock on the slopes, wet dark rock at the waterline.
// The cracks and strata are deliberately crisp: the DoG pass picks them out as dark details.

uniform vec3 grass_light : source_color = vec3(0.45, 0.50, 0.17);
uniform vec3 grass_dark : source_color = vec3(0.17, 0.24, 0.08);
uniform vec3 grass_dry : source_color = vec3(0.55, 0.52, 0.25);
uniform vec3 rock_light : source_color = vec3(0.42, 0.40, 0.37);
uniform vec3 rock_dark : source_color = vec3(0.17, 0.15, 0.14);
uniform vec3 crack_color : source_color = vec3(0.05, 0.045, 0.04);
uniform vec3 wet_color : source_color = vec3(0.08, 0.09, 0.08);
uniform float grass_slope = 0.72;

varying vec3 world_pos;
varying vec3 world_normal;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float vnoise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i + vec3(0, 0, 0)), hash(i + vec3(1, 0, 0)), f.x),
				mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x),
				mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float fbm(vec3 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p = p * 2.03 + vec3(1.7, 9.2, 3.1);
		a *= 0.5;
	}
	return v;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(world_normal);
	float large = fbm(world_pos * 0.035);
	float medium = fbm(world_pos * 0.25);

	// Rock: horizontal strata, warped, plus ridged cracks.
	float strata = sin(world_pos.y * 1.7 + medium * 6.0) * 0.5 + 0.5;
	vec3 rock = mix(rock_dark, rock_light, smoothstep(0.25, 0.85, strata * 0.6 + medium * 0.6));
	float ridge = 1.0 - abs(fbm(world_pos * vec3(0.9, 0.5, 0.9) + vec3(0.0, medium * 2.0, 0.0)) * 2.0 - 1.0);
	float crack = smoothstep(0.93, 0.975, ridge);
	rock *= 0.85 + 0.3 * vnoise(world_pos * 3.0);
	rock = mix(rock, crack_color, crack);

	// Grass: two greens in big patches, sun-bleached in places.
	// Big patches of light/dark/dry grass, then fine blade-scale noise that the paint pass smears away.
	vec3 grass = mix(grass_dark, grass_light, smoothstep(0.3, 0.7, large));
	grass = mix(grass, grass_dry, smoothstep(0.55, 0.8, medium) * 0.6);
	float blades = fbm(world_pos * vec3(3.5, 1.0, 3.5));
	grass *= 0.65 + 0.7 * blades;
	grass = mix(grass, grass_dark * 0.7, smoothstep(0.5, 0.75, fbm(world_pos * 0.5 + vec3(7.0))) * 0.45);

	float g = smoothstep(grass_slope - 0.06, grass_slope + 0.04, n.y + (medium - 0.5) * 0.25);
	vec3 col = mix(rock, grass, g);

	// Dark wet band above the water.
	float wet = 1.0 - smoothstep(0.6, 2.8 + medium * 1.5, world_pos.y);
	col = mix(col, wet_color, wet * 0.85);

	ALBEDO = col;
	ROUGHNESS = mix(0.85, 0.35, wet);
	SPECULAR = 0.3;
}
