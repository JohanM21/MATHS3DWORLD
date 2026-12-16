// Draw pass of the legendary-card sparkles (placed by
// legendary_sparkle_process.gdshader): camera-facing four-point stars with a
// hot white core and faint diagonal rays — the "shiny" sparkle look. Small ones
// rise and twinkle; the corner glint pops big for a moment and turns a little.
//
// PERF: additive, unshaded, no depth write, no shadows; one shared material.
// No per-card fade uniform (instance uniforms don't reach GPU particles):
// math_problem.gd starts/stops emission instead, so sparkles pop in and die out.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 color_a : source_color = vec4(1.0, 0.84, 0.48, 1.0);  // gold
uniform vec4 color_b : source_color = vec4(0.88, 0.74, 1.0, 1.0);  // pale violet (dreamcore)
uniform float size = 0.42;         // metres (quad size: the star itself is ~half of it)
uniform float glint_scale = 2.6;   // corner glint size, × size
uniform float rise = 0.3;          // metres a small sparkle climbs over its life
uniform float energy = 3.0;        // >1 so the glow pass blooms it

varying float v_alpha;
varying float v_rot;
varying vec3 v_color;

void vertex() {
	float life = clamp(INSTANCE_CUSTOM.y, 0.0, 1.0);
	float r = INSTANCE_CUSTOM.z;
	float glint = INSTANCE_CUSTOM.w;

	// Small: soft in/out over the whole life + fast twinkle. Glint: quick pop.
	float small_env = sin(life * PI) * (0.6 + 0.4 * sin(TIME * 9.0 + r * 40.0));
	float glint_env = smoothstep(0.0, 0.05, life) * (1.0 - smoothstep(0.08, 0.24, life));
	float env = mix(small_env, glint_env, glint);

	float s = size * mix(0.55 + 0.9 * r, glint_scale, glint) * (0.4 + 0.6 * env);
	vec3 origin = MODEL_MATRIX[3].xyz + vec3(0.0, life * rise * (1.0 - glint), 0.0);
	// Manual billboard (as in dust_spark.gdshader), ignoring the node's basis.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s,
		vec4(origin, 1.0));

	v_alpha = max(env, 0.0);
	v_rot = mix(r * 0.8, 0.3 + life * 2.0, glint);
	v_color = mix(mix(color_a.rgb, color_b.rgb, step(0.7, r)), vec3(1.0, 0.92, 0.7), glint);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float c = cos(v_rot);
	float sn = sin(v_rot);
	p = mat2(vec2(c, sn), vec2(-sn, c)) * p;

	vec2 a = abs(p);
	float core = exp(-dot(p, p) * 30.0);
	float haze = exp(-dot(p, p) * 6.0) * 0.22;
	// Four long spikes (tapering) + four short diagonal ones.
	float spikes = exp(-a.x * 38.0) * pow(1.0 - a.y, 2.0) + exp(-a.y * 38.0) * pow(1.0 - a.x, 2.0);
	vec2 d = abs(mat2(vec2(0.7071, 0.7071), vec2(-0.7071, 0.7071)) * p);
	float diag = (exp(-d.x * 50.0) * max(1.0 - d.y * 1.8, 0.0) + exp(-d.y * 50.0) * max(1.0 - d.x * 1.8, 0.0)) * 0.4;

	float v = core + haze + spikes + diag;
	ALBEDO = mix(v_color, vec3(1.0), clamp(core * 1.5, 0.0, 1.0)) * energy;
	ALPHA = clamp(v, 0.0, 1.0) * v_alpha;
}
