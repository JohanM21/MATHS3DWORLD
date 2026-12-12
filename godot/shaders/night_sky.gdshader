shader_type sky;

// Dreamcore night sky: gradient + layered procedural stars + stylized spiral galaxies.

uniform vec3 top_color : source_color = vec3(0.03, 0.02, 0.1);
uniform vec3 horizon_color : source_color = vec3(0.3, 0.08, 0.28);
uniform vec3 ground_color : source_color = vec3(0.02, 0.01, 0.05);
uniform float star_density : hint_range(0.0, 1.0) = 0.55;
uniform float star_brightness : hint_range(0.0, 5.0) = 1.3;
uniform float twinkle_speed : hint_range(0.0, 5.0) = 1.5;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

vec2 hash22(vec2 p) {
	return vec2(hash21(p), hash21(p + 17.0));
}

// One star layer tiled over azimuth/elevation so points stay stable on the dome.
float star_layer(vec3 dir, float scale, float sharpness, float seed, float density) {
	float az = atan(dir.z, dir.x);
	float el = asin(clamp(dir.y, -1.0, 1.0));
	vec2 uv = vec2(az, el * 2.0) * scale + seed;
	vec2 cell = floor(uv);
	vec2 f = fract(uv) - 0.5;
	vec2 star_pos = hash22(cell + seed) - 0.5;
	float d = length(f - star_pos * 0.85);
	float roll = hash21(cell * 1.37 + seed);
	float gate = smoothstep(1.0 - density, 1.0 - density + 0.05, roll);
	float star = smoothstep(sharpness, 0.0, d) * gate;
	return star;
}

// Stylized logarithmic-spiral galaxy patch, visible only near center_dir.
float spiral_galaxy(vec3 dir, vec3 center_dir, vec3 up_axis, float arms, float tightness, float scale, out float core) {
	vec3 forward = normalize(center_dir);
	vec3 right = normalize(cross(up_axis, forward));
	vec3 up = cross(forward, right);
	float z = dot(dir, forward);
	core = 0.0;
	if (z < 0.4) {
		return 0.0;
	}
	float x = dot(dir, right);
	float y = dot(dir, up);
	vec2 p = vec2(x, y) / max(z, 0.001) * scale;
	float r = length(p);
	float theta = atan(p.y, p.x);
	float spiral = cos(theta * arms - log(r + 0.0001) * tightness);
	float arm = smoothstep(0.55, 1.0, spiral) * exp(-r * 1.8);
	core = exp(-r * r * 18.0);
	float dust = hash21(floor(p * 40.0)) * 0.15;
	return clamp(arm - dust, 0.0, 1.0);
}

void sky() {
	vec3 dir = EYEDIR;
	float t = clamp(dir.y, -1.0, 1.0);

	vec3 base;
	if (t > 0.0) {
		base = mix(horizon_color, top_color, smoothstep(0.0, 0.7, t));
	} else {
		base = mix(horizon_color, ground_color, smoothstep(0.0, -0.6, t));
	}

	float stars = 0.0;
	stars += star_layer(dir, 220.0, 0.22, 0.0, star_density) * 1.0;
	stars += star_layer(dir, 110.0, 0.18, 7.0, star_density * 0.8) * 0.65;
	stars += star_layer(dir, 55.0, 0.15, 13.0, star_density * 0.6) * 0.4;

	float twinkle = 0.75 + 0.25 * sin(TIME * twinkle_speed + dir.x * 60.0 + dir.z * 41.0);
	stars *= twinkle;
	vec3 star_color = vec3(1.0, 0.96, 1.0) * stars * star_brightness;

	float core1;
	float g1 = spiral_galaxy(dir, normalize(vec3(0.35, 0.55, 0.8)), vec3(0.1, 1.0, 0.0), 2.0, 1.6, 2.4, core1);
	vec3 galaxy1 = mix(vec3(0.55, 0.65, 1.0), vec3(1.0, 0.85, 0.95), g1) * g1 * 0.9;
	galaxy1 += vec3(1.0, 0.95, 0.85) * core1 * 0.8;

	float core2;
	float g2 = spiral_galaxy(dir, normalize(vec3(-0.6, 0.3, -0.5)), vec3(0.0, 1.0, 0.2), 3.0, 1.2, 3.6, core2);
	vec3 galaxy2 = mix(vec3(0.8, 0.55, 1.0), vec3(1.0, 0.9, 0.65), g2) * g2 * 0.75;
	galaxy2 += vec3(1.0, 0.9, 1.0) * core2 * 0.6;

	COLOR = base + star_color + galaxy1 + galaxy2;
}
