shader_type spatial;
// Realistic procedural fire on ONE upright quad (scenes/fx/Fire.tscn).
// Billboarded around its vertical axis (fire always stands up, even on a
// swaying torch), so from any side it shows the full flame. Two layers of
// fBm noise rise through a teardrop-shaped body: the noise erodes the edges
// and the top into separate licks that tear off and vanish, like real fire.
// Colour follows the "heat": hot core -> body colour -> dark smoky tips.
// Additive, so it glows (and blooms with the environment glow).
// PERF: one quad per fire, ~a few thousand pixels on screen, 2 x 4 octaves of
// value noise per pixel; no particles, no extra passes, no TIME in the sky.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec3 core_color : source_color = vec3(1.0, 0.66, 0.96);   // hot heart (not pure white: no blow-out)
uniform vec3 body_color : source_color = vec3(0.72, 0.26, 1.0);  // the flame
uniform vec3 tip_color : source_color = vec3(0.26, 0.02, 0.5);   // cooling licks
uniform float cup_offset = 0.0; // Orange lamps pivot at the cup, even when the pole leans.
uniform float energy = 1.7;
uniform float speed = 1.0;            // upward flow
uniform float turbulence = 1.0;       // how much the licks wander sideways
uniform float width = 0.42;           // half-width of the flame body at its base (0..0.5 of the quad)
uniform float tongues = 7.0;          // across-frequency of the noise that splits the top into licks

varying float phase;

float hash(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			   mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p = p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return v;
}

void vertex() {
	// Y-axis billboard: face the camera horizontally, keep the quad upright.
	vec3 right = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	vec4 center = MODEL_MATRIX[3];
	if (cup_offset > 0.0) {
		// Undo the tilted child offset before rebuilding the upright billboard.
		center.xyz -= MODEL_MATRIX[1].xyz * cup_offset;
		VERTEX.y += cup_offset;
		VERTEX.xy *= vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	}
	vec3 fwd = normalize(cross(right, vec3(0.0, 1.0, 0.0)));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(right, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(fwd, 0.0), center);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	// per-fire phase so neighbouring torches never burn in sync
	phase = fract(dot(NODE_POSITION_WORLD, vec3(0.173, 0.031, 0.237))) * 50.0;
}

void fragment() {
	float x = UV.x - 0.5;          // -0.5 .. 0.5 across
	float h = 1.0 - UV.y;          // 0 at the base .. 1 at the top
	float t = TIME * speed + phase;

	// big slow swirls, then a finer, faster layer warped by them (flows upward)
	float n1 = fbm(vec2(x * 2.5, h * 1.8 - t * 1.2));
	float n2 = fbm(vec2(x * tongues + n1 * 1.5, h * 3.5 - t * 2.4));

	// licks sway more the higher they are
	float xs = x + (n1 - 0.5) * turbulence * 0.3 * h;
	// teardrop body, its width breathing with the slow noise
	float w = width * pow(1.0 - h, 0.6) * (0.85 + 0.3 * n1) + 0.01;
	float body = 1.0 - smoothstep(w * 0.55, w, abs(xs));

	// erosion grows with height; the fine noise splits the top into separate
	// tongues with fairly crisp edges (real flames are sharp-edged + glow)
	float erode = h * 1.15 + (0.5 - n2) * 1.0;
	float flame = body * (1.0 - smoothstep(0.55, 0.85, erode));
	flame *= smoothstep(0.0, 0.08, h);                      // soft root (hidden in the bowl)

	// hotter inner core: a smaller teardrop low in the flame
	float core = (1.0 - smoothstep(w * 0.15, w * 0.6, abs(xs)))
			* (1.0 - smoothstep(0.1, 0.55, h + (0.5 - n1) * 0.3));
	float heat = clamp(flame * 0.5 + core * 0.5 - h * 0.25, 0.0, 1.0);
	vec3 col = mix(tip_color, body_color, smoothstep(0.0, 0.35, heat));
	col = mix(col, core_color, smoothstep(0.6, 0.95, heat));

	ALBEDO = col * energy;
	ALPHA = flame;
}
