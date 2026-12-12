shader_type spatial;
render_mode blend_add, depth_draw_opaque, cull_disabled, unshaded, billboard;

// Soft round glowing mote instead of a flat quad, with a bright core,
// a hazy outer glow, and a slow per-particle twinkle.
uniform vec4 spark_color : source_color = vec4(0.9, 0.8, 1.0, 1.0);
uniform float glow_strength = 2.0;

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

	float core = smoothstep(0.4, 0.0, dist);
	float halo = smoothstep(1.0, 0.0, dist);
	float shape = core * 0.8 + halo * 0.35;

	float twinkle = 0.75 + 0.25 * sin(TIME * 3.0 + twinkle_phase);

	ALBEDO = spark_color.rgb;
	EMISSION = spark_color.rgb * glow_strength * twinkle;
	ALPHA = clamp(shape, 0.0, 1.0) * spark_color.a * twinkle;
}
