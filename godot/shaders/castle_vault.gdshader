// Painted Gothic vault of the Algebra castle: deep night-blue webs covered
// in small gold stars and a faint gold lattice — a "starry heaven" ceiling,
// mysterious rather than the reference's floral gold. Applied by name
// ("Vault") through material_swap.gd to the hall built by
// generate_castle_hall.py, so the vault needs no UVs:
//   s = y + |x|  is an arc-length-like coordinate up the barrel (L1 metric),
//   z            runs along the hall.
// Stars twinkle slowly and are slightly emissive so the glow pass picks them up.
shader_type spatial;
render_mode cull_back;

uniform vec3 base_color : source_color = vec3(0.020, 0.032, 0.105);
uniform vec3 haze_color : source_color = vec3(0.10, 0.05, 0.20);
uniform vec3 gold : source_color = vec3(1.0, 0.74, 0.34);
uniform float star_cell = 1.25;
uniform float star_emission = 2.2;
uniform float lattice_spacing = 3.0;
uniform float lattice_alpha : hint_range(0.0, 1.0) = 0.22;
uniform float twinkle_speed = 0.6;

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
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
}

void fragment() {
	vec2 p = vec2(world_pos.z, world_pos.y + abs(world_pos.x));

	// soft violet haze patches on the blue
	float n = vnoise(p * 0.18) * 0.65 + vnoise(p * 0.5) * 0.35;
	vec3 col = mix(base_color, haze_color, smoothstep(0.45, 0.95, n) * 0.6);

	// gold stars: one per cell, jittered, a few bigger, 4 thin rays each
	vec2 cell = floor(p / star_cell);
	vec2 f = fract(p / star_cell) - 0.5;
	float h = hash21(cell);
	vec2 off = vec2(hash21(cell + 7.1), hash21(cell + 3.7)) - 0.5;
	vec2 q = (f - off * 0.6) * star_cell;
	float size = mix(0.05, 0.16, pow(h, 3.0));
	float core = smoothstep(size, 0.0, length(q));
	float rays = smoothstep(size * 0.35, 0.0, abs(q.x)) * smoothstep(size * 3.0, 0.0, abs(q.y))
	           + smoothstep(size * 0.35, 0.0, abs(q.y)) * smoothstep(size * 3.0, 0.0, abs(q.x));
	float star = clamp(core + rays * 0.7, 0.0, 1.0);
	float tw = 0.65 + 0.35 * sin(TIME * twinkle_speed * (0.5 + h) + h * 40.0);

	// faint diamond lattice (painted tracery)
	vec2 lp = vec2(p.x + p.y, p.x - p.y) / lattice_spacing;
	vec2 lg = abs(fract(lp) - 0.5);
	float lattice = smoothstep(0.035, 0.0, min(lg.x, lg.y)) * lattice_alpha;

	col = mix(col, gold * 0.8, max(star, lattice));
	ALBEDO = col;
	ROUGHNESS = mix(0.85, 0.35, max(star, lattice));
	METALLIC = max(star, lattice) * 0.6;
	EMISSION = gold * star * star_emission * tw + gold * lattice * 0.15;
}
