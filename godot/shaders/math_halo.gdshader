// Slowly turning "magic circle" on the floor under each maths problem: two
// rings, a band of tick marks, a hexagon and a soft pool of light. It makes the
// problems easy to spot from afar and shows where to walk to.
// `legendary` (hardest tier) adds slow light rays, a second counter-rotating
// hexagon, three beads orbiting the outer ring and a breathing pool of light.
//
// PERF: a single flat quad, additive, unshaded, no depth write, no shadows.
// Instance uniforms (shared material) like math_card.gdshader.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

instance uniform vec4 tint : source_color = vec4(0.4, 0.9, 1.0, 1.0);
instance uniform float fade = 1.0;
instance uniform float highlight = 0.0;
instance uniform float legendary = 0.0;

uniform float energy = 1.2;
uniform float spin_speed = 0.25; // radians per second

void fragment() {
	vec2 p = (UV - 0.5) * 2.0; // -1..1
	float r = length(p);
	float aa = fwidth(r) + 1e-4;
	float base_ang = atan(p.y, p.x);

	float ring_outer = 1.0 - smoothstep(0.012, 0.012 + aa, abs(r - 0.92));
	float ring_inner = (1.0 - smoothstep(0.008, 0.008 + aa, abs(r - 0.74))) * 0.7;
	float band = step(0.77, r) * step(r, 0.89);
	float ticks = band * smoothstep(0.6, 0.95, cos((base_ang + TIME * spin_speed) * 36.0)) * 0.5;

	// Hexagon turning the other way: distance to the nearest edge normal.
	float sector = mod(base_ang - TIME * spin_speed * 0.6, 1.0471976) - 0.5235988;
	float hex = r * cos(sector);
	float hex_line = (1.0 - smoothstep(0.006, 0.006 + fwidth(hex) + 1e-4, abs(hex - 0.55))) * 0.6;

	float pool = exp(-r * r * 5.0) * 0.2 * (1.0 + legendary * (0.8 + 0.5 * sin(TIME * 2.2)));
	float v = ring_outer + ring_inner + ticks + hex_line + pool;

	if (legendary > 0.0) {
		float rays = pow(max(cos((base_ang - TIME * 0.12) * 8.0), 0.0), 14.0)
			* smoothstep(0.15, 0.35, r) * (1.0 - smoothstep(0.55, 0.72, r)) * 0.5;
		float sector2 = mod(base_ang + TIME * spin_speed * 0.6 + 0.5235988, 1.0471976) - 0.5235988;
		float hex2 = r * cos(sector2);
		float hex2_line = (1.0 - smoothstep(0.006, 0.006 + fwidth(hex2) + 1e-4, abs(hex2 - 0.55))) * 0.5;
		float beads = smoothstep(0.985, 1.0, cos((base_ang + TIME * 0.7) * 3.0))
			* (1.0 - smoothstep(0.02, 0.035, abs(r - 0.92))) * 1.5;
		v += legendary * (rays + hex2_line + beads);
	}
	v *= 1.0 - smoothstep(0.96, 1.0, r);

	ALBEDO = tint.rgb * energy * (1.0 + highlight);
	ALPHA = clamp(v, 0.0, 1.0) * fade;
}
