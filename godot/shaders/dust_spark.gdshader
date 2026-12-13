shader_type spatial;
render_mode blend_add, depth_draw_opaque, cull_disabled, unshaded, billboard;

// Soft round glowing mote instead of a flat quad, with a bright core,
// a hazy outer glow, and a slow per-particle twinkle.
uniform vec4 spark_color : source_color = vec4(0.9, 0.8, 1.0, 1.0);
uniform float glow_strength = 1.0;

varying float twinkle_phase;

void vertex() {
	// Hash each particle's world position into a stable per-particle phase
	// so sparks twinkle out of sync with one another.
	vec3 origin = MODEL_MATRIX[3].xyz;
	twinkle_phase = fract(sin(dot(origin, vec3(12.9898, 78.233, 37.719))) * 43758.5453) * 6.28318;
}

void fragment() {
	vec2 centered = UV - vec2(0.5);
	float dist = length(centered) * 2.0;
	float angle = atan(centered.y, centered.x);

	// Layered angular noise breaks the silhouette into an irregular
	// speck of dust instead of a circle or a square.
	float wobble = sin(angle * 3.0 + twinkle_phase) * 0.16
		+ sin(angle * 7.0 + twinkle_phase * 2.3) * 0.09
		+ sin(angle * 13.0 + twinkle_phase * 0.7) * 0.05;
	float edge = 0.45 + wobble;

	// Sharper body edge so the irregular shape stays readable instead of
	// being smeared round by bloom; a faint haze gives it a bit of glow.
	float body = smoothstep(edge, edge - 0.22, dist);
	float haze = smoothstep(edge + 0.35, 0.0, dist) * 0.25;
	float shape = body + haze;

	float twinkle = 0.7 + 0.3 * sin(TIME * 3.0 + twinkle_phase);

	ALBEDO = spark_color.rgb;
	EMISSION = spark_color.rgb * glow_strength * twinkle;
	ALPHA = clamp(shape, 0.0, 1.0) * spark_color.a * twinkle;
}
