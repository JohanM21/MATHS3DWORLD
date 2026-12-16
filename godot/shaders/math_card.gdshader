// Translucent "playing card" behind each floating maths problem (No Game No
// Life motif): dark indigo glass fill, neon double border with a soft outer
// glow, diamond pips in the corners and a slow diagonal light sweep.
// `legendary` (hardest tier): holographic rainbow foil band sweeping the face
// (like a shiny trading card), a breathing border and a wider, pulsing glow.
//
// PERF: unshaded, no depth write, no shadows; drawn on a unit QuadMesh that
// math_problem.gd scales to the text size. Colour / size / fade / highlight
// are *instance* uniforms, so all cards share ONE material (no per-card
// material copies) and changing them costs no shader recompiles.
// render_priority (set on the material) keeps the cards drawn after the glass
// ground so the floor never blends over them.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

instance uniform vec4 tint : source_color = vec4(0.4, 0.9, 1.0, 1.0); // tier colour
instance uniform vec2 card_size = vec2(2.0, 0.9);                      // metres (= node scale)
instance uniform float fade = 1.0;       // 0 hidden .. 1 shown (spawn / vanish)
instance uniform float highlight = 0.0;  // 0..1 when the player looks at it from nearby
instance uniform float legendary = 0.0;  // 1 for the hardest tier (math_problem.gd)

uniform float fill_alpha : hint_range(0.0, 1.0) = 0.62;
uniform float border_width = 0.02;      // metres
uniform float glow_width = 0.12;        // metres of soft glow outside the border
uniform float corner_radius = 0.12;
uniform float border_energy = 2.4;      // >1 so the glow pass blooms it
uniform float sweep_strength = 0.07;

float rounded_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + vec2(r);
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 p = (UV - 0.5) * card_size;                    // metres from the centre
	vec2 half_size = card_size * 0.5 - vec2(glow_width); // leave room for the glow
	float d = rounded_box(p, half_size, corner_radius);
	float aa = fwidth(d) + 1e-4;

	float inside = 1.0 - smoothstep(-aa, aa, d);
	float line = 1.0 - smoothstep(border_width * 0.5, border_width * 0.5 + aa, abs(d));

	// Thin inner frame + corner diamonds, like a card face.
	float inset = 0.07;
	float d2 = rounded_box(p, half_size - vec2(inset), max(corner_radius - inset, 0.02));
	float line2 = (1.0 - smoothstep(border_width * 0.2, border_width * 0.2 + aa, abs(d2))) * 0.5;
	vec2 c = abs(p) - (half_size - vec2(inset));
	float pip = 1.0 - smoothstep(0.035, 0.035 + aa, abs(c.x) + abs(c.y));

	// Soft outer glow, stronger when highlighted.
	float outer = clamp(max(d, 0.0) / glow_width, 0.0, 1.0);
	float breathe = 0.6 + 0.4 * sin(TIME * 2.2);
	float glow = (1.0 - outer) * (1.0 - outer) * (1.0 - inside)
		* (0.35 + 0.45 * highlight + 0.3 * legendary * breathe);

	// Fill: violet at the top fading to deep indigo, plus a slow light sweep.
	vec3 fill = mix(vec3(0.13, 0.05, 0.24), vec3(0.02, 0.01, 0.07), UV.y);
	float s = fract(p.x * 0.35 + p.y * 0.2 - TIME * 0.12);
	float sweep = smoothstep(0.0, 0.04, s) * (1.0 - smoothstep(0.04, 0.1, s));
	fill += vec3(sweep * sweep_strength) + tint.rgb * 0.05 * (1.0 + highlight);

	// Legendary foil: a soft rainbow band, slower and wider than the white sweep.
	vec3 rainbow = 0.5 + 0.5 * cos(6.28318 * (p.x * 0.25 - p.y * 0.15 + TIME * 0.08 + vec3(0.0, 0.33, 0.67)));
	float s2 = fract(p.x * 0.22 - p.y * 0.3 - TIME * 0.18);
	float foil = smoothstep(0.0, 0.12, s2) * (1.0 - smoothstep(0.12, 0.32, s2));
	fill += rainbow * foil * 0.16 * legendary;

	vec3 neon = tint.rgb * border_energy * (1.0 + 0.7 * highlight) * (1.0 + 0.3 * legendary * breathe);
	neon = mix(neon, rainbow * border_energy, 0.3 * legendary * foil); // foil catches the border too
	float neon_amt = clamp(line + line2 + pip, 0.0, 1.0);
	vec3 col = mix(fill, neon, neon_amt);
	col = mix(col, neon, step(0.0, d)); // outside the card only the glow remains

	float a = max(inside * (fill_alpha + 0.12 * highlight), max(neon_amt, glow));
	ALBEDO = col;
	ALPHA = clamp(a, 0.0, 1.0) * fade;
}
