shader_type spatial;
render_mode cull_back;
#include "res://shaders/desert_light.gdshaderinc"

uniform vec3 crest_color : source_color = vec3(0.91, 0.73, 0.49);
uniform vec3 trough_color : source_color = vec3(0.55, 0.37, 0.23);
uniform float trough_low = -0.5;     // world y: fully "trough" below this
uniform float crest_high = 7.0;      // fully "crest" above this
uniform float ripple_scale = 2.8;    // ripples per metre
uniform vec2 wind_dir = vec2(0.78, 0.62);
uniform float ripple_strength : hint_range(0.0, 1.0) = 0.23;
uniform float ripple_fade_distance = 30.0;


uniform float roughness_value : hint_range(0.0, 1.0) = 0.92;

varying vec3 world_pos;
varying vec3 world_nrm;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
			   mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 p = world_pos.xz;
	float dist = length(CAMERA_POSITION_WORLD - world_pos);

	// colour by height (crests catch the light) and slope (steep lee faces darker)
	float hgt = smoothstep(trough_low, crest_high, world_pos.y);
	float slope = 1.0 - clamp(world_nrm.y, 0.0, 1.0);
	float n = vnoise(p * 0.08) * 0.6 + vnoise(p * 0.6) * 0.4;
	vec3 col = mix(trough_color, crest_color, clamp(hgt * 0.8 + 0.25 * n, 0.0, 1.0));
	col = mix(col, trough_color * 0.8, smoothstep(0.25, 0.7, slope) * 0.6);

	// Wind stretches small ridges across the slope. Two drifting wave
	// families interfere, so crests split, merge and die out in pockets.
	vec2 wd = normalize(wind_dir);
	vec2 local = p - vec2(0.0,346.0);
	vec2 uv = vec2(dot(local, wd), dot(local, vec2(-wd.y, wd.x)));
	// Estimate footprint from smooth normals so triangle edges don't cut through ripples.
	float pixel = (2.0 * dist / (VIEWPORT_SIZE.y * PROJECTION_MATRIX[1][1]))
		/ max(0.18, abs(dot(VIEW, NORMAL)));
	float fade = (1.0 - smoothstep(0.035, 0.13, pixel))
		* (1.0 - smoothstep(9.0, ripple_fade_distance, dist));
	float relief = 0.0;
	float grain = 0.0;
	float grit = (vnoise(uv * vec2(8.7, 5.2)) - 0.5) * (1.0 - smoothstep(0.045, 0.12, pixel));
	col *= 0.93 + 0.15 * n + 0.19 * grit;
	if (fade > 0.0) {
		float drift = vnoise(uv * vec2(0.27, 0.42));
		float warp = vnoise(uv * vec2(0.85, 1.3));
		float shelter = 0.35 + 0.65 * smoothstep(0.19, 0.75, drift + 0.38 * (n - 0.5));
		float phase = uv.x * ripple_scale + 1.45 * drift + 0.32 * warp;
		float wave = mix(sin(TAU * phase), sin(TAU * (phase * 0.73 + uv.y * 0.24 + n)), warp);
		relief = (wave + 0.32 * wave * wave) * shelter * fade * (1.0 - smoothstep(0.09, 0.4, slope));
		grain = (hash21(floor(uv * 52.0)) - 0.5) * (1.0 - smoothstep(0.008, 0.025, pixel));
		// Side lighting catches the steep lee edge even in indirect light.
		col *= 1.0 + 0.24 * relief + 0.17 * grain + 0.11 * (warp - 0.5) * fade;
	}
	// Screen derivatives recover the actual ridge direction without
	// resampling the noise. Keep displaced normals on the original mesh.
	float height = relief * ripple_strength / (TAU * ripple_scale) + grain * 0.0014 + grit * 0.004;
	vec3 rx = cross(dFdy(VERTEX), NORMAL);
	vec3 ry = cross(NORMAL, dFdx(VERTEX));
	float det = dot(dFdx(VERTEX), rx);
	NORMAL = normalize(NORMAL - (rx * dFdx(height) + ry * dFdy(height)) * sign(det) / max(abs(det), 1e-9));
	// Contact shade follows the column grid, including its wider central aisle.
	vec2 grid = vec2(abs(p.x) - 9.0, p.y - 292.0);
	vec2 cell = clamp(round(grid / vec2(14.0,13.0)), vec2(0.0), vec2(3.0,11.0));
	vec2 foot = grid - cell * vec2(14.0,13.0);
	float radius = cell.x < 0.5 ? 2.7 : 2.2;
	float shade = 1.0 - smoothstep(radius * 0.86, radius + 3.2, length(foot));
	// Project broken sunlight along light_shaft.gd's sun_slope.
	vec2 ray = nearest_opening(p - vec2(0.19,-0.095) * (31.5 - world_pos.y));
	ray.y += (n - 0.5) * 2.2;
	float pool = exp(-dot(ray * vec2(0.036,0.28),ray));
	col *= 0.86 + 0.29 * smoothstep(-0.45,0.45,dot(world_nrm.xz, -wd));
	ALBEDO = col * (1.0 - 0.56 * shade);
	EMISSION = ALBEDO * vec3(1.0,0.72,0.39) * pool * (0.36 + 0.6 * n + 0.2 * relief);
	ROUGHNESS = clamp(roughness_value + 0.09 * grain - 0.06 * relief, 0.0, 1.0);
	SPECULAR = 0.26;
}
