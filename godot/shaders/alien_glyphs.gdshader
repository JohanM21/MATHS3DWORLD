// =============================================================================
// Alien glyphs — painted plaster of the Discrete region's buried temple
// (generate_discrete_temple.py: "GlyphColumn", "LotusCapital", "GlyphWall*",
// swapped in by material_swap.gd). Fully procedural, no textures.
// -----------------------------------------------------------------------------
// Layout, like the reference's Egyptian columns, in metres up from the base:
//   0 .. 3.2     big black nested chevrons (mostly buried in the sand)
//   3.5 .. 11    two rows of figures (lower row on shafts becomes red tape)
//                topped by maths symbols
//   11.35 ..     vertical registers of small glyphs (separated by thin lines)
//   column top   coloured block frieze + papyrus bindings under the capital
// Glyphs = an unreadable alien script (random strokes on a 3x3 node grid,
// rings, dots, cartouches) mixed with discrete-maths signs (Σ ∀ ∃ ∞ ∈ ≡ K4
// graph ¬ ∧ → binomial ⊕ π tree ! clock) — `math_share` of them.
// Then wear: flaked plaster (bare stone, glyph gone), faded paint, soot high
// up, sand dust near the ground and on every upward face.
//
// mode 0 COLUMN  : UV.x = glyph cells around the shaft (integer -> seamless),
//                  UV.y = metres above the base, UV2.x = shaft height
// mode 1 CAPITAL : UV.x = papyrus ribs around, UV.y = 0..1 up the capital
// mode 2 WALL    : world-mapped (horizontal = x or z by the face normal,
//                  vertical = world y - base_y), full band layout
// mode 3 TEXT    : world-mapped, glyph registers only (stair shaft, obelisks)
// PERF: one glyph cell evaluated per pixel (<= ~20 segment distances).
// =============================================================================
shader_type spatial;
render_mode cull_back;

uniform int mode = 0;
uniform float base_y = -1.0;          // walls: world height where the layout starts
uniform float cell = 0.95;            // walls: glyph cell size (m); columns: UV.x is in cells
uniform float math_share : hint_range(0.0, 1.0) = 0.3;
uniform float stroke = 0.055;         // glyph stroke half-width (cell units)
uniform float tape_interval : hint_range(0.5, 4.0) = 1.6;
uniform float tape_glow : hint_range(0.0, 4.0) = 1.45;

group_uniforms Paint;
uniform vec3 plaster_color : source_color = vec3(0.80, 0.72, 0.58);
uniform vec3 stone_color : source_color = vec3(0.58, 0.47, 0.36);   // under flaked plaster
uniform vec3 ink_color : source_color = vec3(0.085, 0.05, 0.035);
uniform vec3 blue_color : source_color = vec3(0.18, 0.38, 0.52);
uniform vec3 turquoise_color : source_color = vec3(0.45, 0.68, 0.70);
uniform vec3 red_color : source_color = vec3(0.52, 0.17, 0.09);
uniform vec3 ochre_color : source_color = vec3(0.76, 0.52, 0.22);

group_uniforms Wear;
uniform vec3 sand_color : source_color = vec3(0.60, 0.38, 0.20);
uniform float sand_level = 4.0;       // world y: dusted below this (-100 = never)
uniform float flaking : hint_range(0.0, 1.0) = 0.16;
uniform float paint_fade : hint_range(0.0, 1.0) = 0.3;
uniform float soot : hint_range(0.0, 1.0) = 0.25;
uniform float soot_start = 17.0;      // world y where the soot starts / is full
uniform float soot_end = 28.0;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.85;
group_uniforms;

varying vec3 world_pos;
varying vec3 world_nrm;

const vec4 STROKES[20] = vec4[20](
	// 3x3 node grid (0..2), horizontals, verticals, diagonals
	vec4(0.0, 0.0, 1.0, 0.0), vec4(1.0, 0.0, 2.0, 0.0), vec4(0.0, 1.0, 1.0, 1.0), vec4(1.0, 1.0, 2.0, 1.0), vec4(0.0, 2.0, 1.0, 2.0), vec4(1.0, 2.0, 2.0, 2.0),
	vec4(0.0, 0.0, 0.0, 1.0), vec4(0.0, 1.0, 0.0, 2.0), vec4(1.0, 0.0, 1.0, 1.0), vec4(1.0, 1.0, 1.0, 2.0), vec4(2.0, 0.0, 2.0, 1.0), vec4(2.0, 1.0, 2.0, 2.0),
	vec4(0.0, 0.0, 1.0, 1.0), vec4(1.0, 0.0, 0.0, 1.0), vec4(1.0, 0.0, 2.0, 1.0), vec4(2.0, 0.0, 1.0, 1.0),
	vec4(0.0, 1.0, 1.0, 2.0), vec4(1.0, 1.0, 0.0, 2.0), vec4(1.0, 1.0, 2.0, 2.0), vec4(2.0, 1.0, 1.0, 2.0));

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// ------------------------------------------------------------------ hashing
uint hash_u(int x, int y, uint salt) {
	uint h = uint(x + 65536) * 1597334677u ^ uint(y + 65536) * 3812015801u ^ salt * 2654435769u;
	h ^= h >> 15u;
	h *= 2246822519u;
	h ^= h >> 13u;
	h *= 3266489917u;
	h ^= h >> 16u;
	return h;
}

float h01(uint h) {
	return float(h & 65535u) / 65535.0;
}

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

float fbm(vec2 p) {
	return 0.5 * vnoise(p) + 0.3 * vnoise(p * 2.13 + 7.1) + 0.2 * vnoise(p * 4.37 + 3.3);
}

// ------------------------------------------------------------------ 2D SDFs
float sd_seg(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return length(pa - ba * h);
}

float sd_ring(vec2 p, vec2 c, float r) {
	return abs(length(p - c) - r);
}

// filled disc: negative inside (still drawn as ink)
float sd_disc(vec2 p, vec2 c, float r) {
	return length(p - c) - r;
}

// arc of a ring, kept where (p - c).x * side <= 0 (an open "(" or "∈")
float sd_arc(vec2 p, vec2 c, float r, float side) {
	vec2 q = p - c;
	if (q.x * side <= 0.0) {
		return abs(length(q) - r);
	}
	return min(length(q - vec2(0.0, r)), length(q + vec2(0.0, r)));
}

// ------------------------------------------------------------------ glyphs
// Alien script: strokes between the 3x3 nodes (~5 of 20), rings, dots and an
// occasional cartouche. p in cell units, centred (-0.5 .. 0.5).
float alien_glyph(vec2 p, uint h1, uint h2, uint h3) {
	uint mask = h1 & h2 & 1048575u;
	if (mask == 0u) {
		mask = 528u; // a spine + a bar, never empty
	}
	float d = 1.0e3;
	for (int i = 0; i < 20; i++) {
		if (((mask >> uint(i)) & 1u) == 0u) {
			continue;
		}
		vec4 s = STROKES[i];
		d = min(d, sd_seg(p, (s.xy - 1.0) * 0.3, (s.zw - 1.0) * 0.3));
	}
	vec2 node = (vec2(float(h3 % 3u), float((h3 >> 2u) % 3u)) - 1.0) * 0.3;
	if (((h3 >> 4u) & 3u) == 0u) {
		d = min(d, sd_ring(p, node, 0.11));
	}
	if (((h3 >> 6u) & 3u) == 1u) {
		d = min(d, sd_disc(p, -node, 0.06));
	}
	if (((h3 >> 8u) & 7u) == 2u) {
		d = min(d, sd_ring(p, vec2(0.0), 0.44)); // cartouche
	}
	if (((h3 >> 11u) & 7u) == 3u) {
		d = min(d, sd_arc(p, node + vec2(0.0, 0.08), 0.14, -1.0)); // hook
	}
	return d;
}

// Discrete-maths signs hidden in the script. p in cell units.
float math_symbol(int k, vec2 p) {
	float d = 1.0e3;
	if (k == 0) { // Σ
		d = min(min(sd_seg(p, vec2(0.28, 0.36), vec2(-0.28, 0.36)), sd_seg(p, vec2(-0.28, 0.36), vec2(0.06, 0.0))),
				min(sd_seg(p, vec2(0.06, 0.0), vec2(-0.28, -0.36)), sd_seg(p, vec2(-0.28, -0.36), vec2(0.28, -0.36))));
	} else if (k == 1) { // ∀
		d = min(min(sd_seg(p, vec2(-0.28, 0.36), vec2(0.0, -0.36)), sd_seg(p, vec2(0.0, -0.36), vec2(0.28, 0.36))),
				sd_seg(p, vec2(-0.15, 0.02), vec2(0.15, 0.02)));
	} else if (k == 2) { // ∃
		d = min(min(sd_seg(p, vec2(0.26, 0.36), vec2(0.26, -0.36)), sd_seg(p, vec2(-0.26, 0.36), vec2(0.26, 0.36))),
				min(sd_seg(p, vec2(-0.18, 0.0), vec2(0.26, 0.0)), sd_seg(p, vec2(-0.26, -0.36), vec2(0.26, -0.36))));
	} else if (k == 3) { // ∞
		d = min(sd_ring(p, vec2(-0.15, 0.0), 0.14), sd_ring(p, vec2(0.15, 0.0), 0.14));
	} else if (k == 4) { // ∈
		d = min(sd_arc(p, vec2(0.1, 0.0), 0.28, 1.0), sd_seg(p, vec2(-0.18, 0.0), vec2(0.1, 0.0)));
	} else if (k == 5) { // ≡
		d = min(min(sd_seg(p, vec2(-0.28, 0.17), vec2(0.28, 0.17)), sd_seg(p, vec2(-0.28, 0.0), vec2(0.28, 0.0))),
				sd_seg(p, vec2(-0.28, -0.17), vec2(0.28, -0.17)));
	} else if (k == 6) { // K4: the complete graph on 4 vertices
		vec2 a = vec2(-0.27, -0.27), b = vec2(0.27, -0.27), c = vec2(0.27, 0.27), e = vec2(-0.27, 0.27);
		d = min(min(min(sd_seg(p, a, b), sd_seg(p, b, c)), min(sd_seg(p, c, e), sd_seg(p, e, a))),
				min(sd_seg(p, a, c), sd_seg(p, b, e)));
		d = min(d, min(min(sd_disc(p, a, 0.08), sd_disc(p, b, 0.08)), min(sd_disc(p, c, 0.08), sd_disc(p, e, 0.08))));
	} else if (k == 7) { // ¬
		d = min(sd_seg(p, vec2(-0.28, 0.08), vec2(0.26, 0.08)), sd_seg(p, vec2(0.26, 0.08), vec2(0.26, -0.16)));
	} else if (k == 8) { // ∧
		d = min(sd_seg(p, vec2(-0.26, -0.3), vec2(0.0, 0.32)), sd_seg(p, vec2(0.0, 0.32), vec2(0.26, -0.3)));
	} else if (k == 9) { // →
		d = min(sd_seg(p, vec2(-0.3, 0.0), vec2(0.3, 0.0)),
				min(sd_seg(p, vec2(0.3, 0.0), vec2(0.13, 0.15)), sd_seg(p, vec2(0.3, 0.0), vec2(0.13, -0.15))));
	} else if (k == 10) { // binomial ( : )
		vec2 q = vec2(abs(p.x), p.y);
		d = abs(q.y) < 0.33 ? abs(length(q - vec2(-0.12, 0.0)) - 0.4) : 1.0e3;
		d = min(d, min(sd_disc(p, vec2(0.0, 0.14), 0.06), sd_disc(p, vec2(0.0, -0.14), 0.06)));
	} else if (k == 11) { // ⊕
		d = min(sd_ring(p, vec2(0.0), 0.26),
				min(sd_seg(p, vec2(-0.26, 0.0), vec2(0.26, 0.0)), sd_seg(p, vec2(0.0, -0.26), vec2(0.0, 0.26))));
	} else if (k == 12) { // π
		d = min(sd_seg(p, vec2(-0.3, 0.26), vec2(0.3, 0.26)),
				min(sd_seg(p, vec2(-0.14, 0.26), vec2(-0.17, -0.32)), sd_seg(p, vec2(0.14, 0.26), vec2(0.19, -0.32))));
	} else if (k == 13) { // rooted tree
		d = min(sd_seg(p, vec2(0.0, 0.3), vec2(-0.2, 0.0)), sd_seg(p, vec2(0.0, 0.3), vec2(0.2, 0.0)));
		d = min(d, min(sd_seg(p, vec2(-0.2, 0.0), vec2(-0.3, -0.3)), sd_seg(p, vec2(-0.2, 0.0), vec2(-0.1, -0.3))));
		d = min(d, sd_seg(p, vec2(0.2, 0.0), vec2(0.22, -0.3)));
		d = min(d, min(sd_disc(p, vec2(0.0, 0.3), 0.07), min(sd_disc(p, vec2(-0.3, -0.3), 0.06), sd_disc(p, vec2(0.22, -0.3), 0.06))));
	} else if (k == 14) { // ! (factorial)
		d = min(sd_seg(p, vec2(0.0, 0.34), vec2(0.0, -0.1)), sd_disc(p, vec2(0.0, -0.29), 0.065));
	} else { // clock (mod n)
		d = min(sd_ring(p, vec2(0.0), 0.28),
				min(sd_seg(p, vec2(0.0), vec2(0.0, 0.19)), sd_seg(p, vec2(0.0), vec2(0.14, -0.04))));
		for (int i = 0; i < 6; i++) {
			float a = float(i) * 1.0472;
			d = min(d, sd_disc(p, vec2(sin(a), cos(a)) * 0.28, 0.035));
		}
	}
	return d;
}

// one cell of script: alien or maths, by hash
float script_cell(vec2 p, ivec2 id, uint salt) {
	uint h1 = hash_u(id.x, id.y, salt);
	uint h2 = hash_u(id.x, id.y, salt + 17u);
	uint h3 = hash_u(id.x, id.y, salt + 41u);
	if (h01(h3 >> 16u) < math_share) {
		return math_symbol(int(h1 % 16u), p);
	}
	return alien_glyph(p, h1, h2, h3);
}

float inked(float d, float w, float aa) {
	return 1.0 - smoothstep(w - aa, w + aa, d);
}

// ------------------------------------------------------------------ figures
// A tall being (metres, x in -0.95..0.95, y in 0..3.6), facing +x. Returns
// the ink distance; fills: x = torso, y = skirt, z = head (0/1).
float figure(vec2 q, uint h, out vec3 fills) {
	float d = 1.0e3;
	// head (4 kinds of strange heads)
	vec2 hc = vec2(0.0, 3.0);
	uint kind = h % 4u;
	vec2 hq = q - hc;
	if (kind == 1u) {
		hq.y *= 0.7; // tall oval
	}
	float head = length(hq) - 0.24;
	fills.z = step(head, 0.0);
	d = min(d, abs(head));
	if (kind == 1u) {
		d = min(d, sd_seg(q, vec2(0.18, 3.02), vec2(0.44, 2.9)));       // beak
	} else if (kind == 2u) {
		d = min(min(d, sd_seg(q, vec2(0.0, 3.24), vec2(0.0, 3.46))), sd_ring(q, vec2(0.0, 3.53), 0.08));
	} else if (kind == 3u) {
		d = min(min(d, sd_seg(q, vec2(-0.1, 3.2), vec2(-0.24, 3.48))), sd_seg(q, vec2(0.1, 3.2), vec2(0.24, 3.48)));
	}
	d = min(d, sd_seg(q, vec2(0.0, 2.76), vec2(0.0, 2.62)));            // neck
	// torso: trapezoid 1.7 .. 2.62
	float t = clamp((q.y - 1.7) / 0.92, 0.0, 1.0);
	float hw = mix(0.2, 0.34, t);
	fills.x = step(abs(q.x), hw) * step(1.7, q.y) * step(q.y, 2.62);
	d = min(d, sd_seg(q, vec2(-0.2, 1.7), vec2(-0.34, 2.62)));
	d = min(d, sd_seg(q, vec2(0.2, 1.7), vec2(0.34, 2.62)));
	d = min(d, sd_seg(q, vec2(-0.34, 2.62), vec2(0.34, 2.62)));
	// skirt: 0.95 .. 1.7
	float s = clamp((q.y - 0.95) / 0.75, 0.0, 1.0);
	float sw = mix(0.38, 0.2, s);
	fills.y = step(abs(q.x), sw) * step(0.95, q.y) * step(q.y, 1.7);
	d = min(d, sd_seg(q, vec2(-0.38, 0.95), vec2(-0.2, 1.7)));
	d = min(d, sd_seg(q, vec2(0.38, 0.95), vec2(0.2, 1.7)));
	d = min(d, sd_seg(q, vec2(-0.38, 0.95), vec2(0.38, 0.95)));
	d = min(d, sd_seg(q, vec2(-0.2, 1.7), vec2(0.2, 1.7)));
	// legs + feet
	d = min(d, min(sd_seg(q, vec2(-0.1, 0.95), vec2(-0.14, 0.12)), sd_seg(q, vec2(0.1, 0.95), vec2(0.17, 0.12))));
	d = min(d, min(sd_seg(q, vec2(-0.14, 0.12), vec2(0.0, 0.1)), sd_seg(q, vec2(0.17, 0.12), vec2(0.32, 0.1))));
	// front arm holds a staff crowned by a maths symbol
	d = min(d, min(sd_seg(q, vec2(0.34, 2.55), vec2(0.55, 2.15)), sd_seg(q, vec2(0.55, 2.15), vec2(0.64, 2.42))));
	d = min(d, sd_seg(q, vec2(0.66, 0.1), vec2(0.66, 3.05)));
	d = min(d, math_symbol(int((h >> 3u) % 16u), (q - vec2(0.66, 3.32)) / 0.5) * 0.5);
	// back arm offers an alien sign
	d = min(d, min(sd_seg(q, vec2(-0.34, 2.55), vec2(-0.52, 2.08)), sd_seg(q, vec2(-0.52, 2.08), vec2(-0.4, 1.86))));
	d = min(d, alien_glyph((q - vec2(-0.66, 1.62)) / 0.42, h * 7u + 3u, h * 13u + 5u, h >> 7u) * 0.42);
	return d;
}

// ------------------------------------------------------------------ main
// Undo the column shift before looking up the row. Each lane moves as a
// unit, locks onto the grid, then waits while the other axis advances.
float tape_distance(vec2 grid, float circumference, float phase) {
	float lane = mod(floor(grid.x), 3.0);
	float t = phase - 0.21 * lane;
	grid.y -= (lane == 1.0 ? -1.0 : 1.0) *
		(smoothstep(1.0, 1.26, t) - smoothstep(2.0, 2.26, t));
	lane = mod(floor(grid.y), 4.0);
	t = phase - 0.16 * lane;
	grid.x -= (lane < 2.0 ? 1.0 : -1.0) *
		(smoothstep(0.0, 0.26, t) - smoothstep(3.0, 3.26, t));
	grid.x = mod(grid.x, circumference);
	ivec2 id = ivec2(floor(grid));
	uint code = hash_u(id.x, id.y, 52u);
	vec2 p = (fract(grid) - 0.5) / 0.82;
	if ((code & 3u) == 0u) {
		return math_symbol(int((code >> 2u) % 12u), p);
	}
	if ((code & 4u) == 0u) {
		return abs(length(vec2(p.x, max(abs(p.y) - 0.15, 0.0))) - 0.21);
	}
	return min(sd_seg(p, vec2(0.0, -0.36), vec2(0.0, 0.36)),
		min(sd_seg(p, vec2(-0.15, 0.21), vec2(0.0, 0.36)),
			sd_seg(p, vec2(-0.16, -0.36), vec2(0.16, -0.36))));
}

void fragment() {
	// surface coordinates: u in cells (around / along), v in metres (up)
	vec2 uvc;
	float shaft_top = 1.0e5;
	if (mode <= 1) {
		// Blender's glTF exporter writes V as 1 - height, even for metre UVs.
		// Restore height so the shaft actually reaches both animated bands.
		uvc = vec2(UV.x, 1.0 - UV.y);
		shaft_top = UV2.x;
	} else {
		vec3 an = abs(world_nrm);
		float hor = an.x > an.z ? world_pos.z : world_pos.x;
		if (an.y > 0.75) {
			hor = world_pos.x; // tops of walls/beams: just keep the script running
		}
		uvc = vec2(hor / cell, world_pos.y - base_y);
	}
	// derivative-based antialiasing (computed here, before any branching)
	vec2 duv = fwidth(uvc);
	float aa_cell = max(duv.x, duv.y / cell) * 0.9 + 0.002;  // in cell units
	float aa_m = aa_cell * cell;                              // in metres

	vec3 col = plaster_color;
	float ink = 0.0;
	vec3 paint = vec3(0.0);
	float painted = 0.0;
	float v = uvc.y;
	float u = uvc.x;

	float luminous = 0.0;
	if (mode == 0 && ((v >= 3.5 && v < 7.25) || (v >= 11.35 && v < shaft_top - 1.3))) {
		// 18 and 15 cells per revolution in generate_discrete_temple.py.
		float count = shaft_top > 19.0 ? 18.0 : 15.0;
		float bottom = v < 11.35 ? 3.5 : 11.35;
		float top = v < 11.35 ? 7.25 : shaft_top - 1.3;
		float edge = min(v - bottom, top - v);
		float phase = mod(TIME / tape_interval + (v < 11.35 ? 0.0 : 1.7), 4.0);
		float rows = round((top - bottom) / cell);
		float row = (v - bottom) * rows / (top - bottom) + floor(bottom * 4.0);
		float d = tape_distance(vec2(u, row), count, phase);
		float aa = max(0.002, aa_cell * 0.72);
		float visible = smoothstep(0.05, 0.17, edge) * (1.0 - smoothstep(0.07, 0.18, aa));
		luminous = visible * (inked(d, 0.044, aa) + 0.14 * inked(d, 0.085, 0.07));
		col *= 0.57;
		ink = max(inked(edge, 0.035, aa_m), visible * inked(d, 0.069, aa));
	} else if (mode == 1) {
		// ---------------- papyrus capital: sepals at the foot, blue ribs above
		float rib = floor(u);
		float f = fract(u);
		float y = clamp(v, 0.0, 1.0);
		col = mix(blue_color, turquoise_color, mod(rib, 2.0));
		col = mix(col, plaster_color, smoothstep(0.35, 1.0, y) * 0.45);      // lighter toward the rim
		ink = max(ink, inked(min(f, 1.0 - f), 0.05, duv.x + 0.01));          // rib edges
		if (y < 0.28) {
			float leaf = abs(f - 0.5) * 2.0 - (1.0 - y / 0.28);
			col = leaf < 0.0 ? mix(turquoise_color, blue_color, 0.35) : ochre_color * 0.85;
			ink = max(ink, inked(abs(leaf) * 0.25, 0.012, duv.x * 0.5 + 0.004));
			ink = max(ink, inked(abs(y - 0.06), 0.012, duv.y + 0.004));
		}
		float rim = y - 0.94;
		if (rim > 0.0) {
			col = mix(red_color, ochre_color, step(0.025, rim));
		}
	} else if (mode == 3 || (mode == 2 && v >= 11.35)) {
		// ---------------- registers of small glyphs
		float vv = (mode == 3 ? v : v - 11.35) / cell;
		vec2 cid = floor(vec2(u, vv));
		vec2 p = (vec2(u, vv) - cid - 0.5) / 0.8;
		ivec2 id = ivec2(cid);
		float d = script_cell(p, id, 1u) * 0.8;
		ink = inked(d, stroke, aa_cell);
		// thin register lines between the glyph columns
		float fu = fract(u);
		ink = max(ink, inked(min(fu, 1.0 - fu), 0.012, aa_cell));
		uint hc = hash_u(id.x, id.y, 99u);
		if ((hc & 7u) == 0u) {
			paint = (hc & 8u) == 0u ? red_color : blue_color;
			painted = 1.0;
		}
	} else if (mode == 0 && v >= shaft_top - 1.3) {
		// ---------------- column top: coloured block frieze + papyrus bindings
		float y = v - (shaft_top - 1.3);
		if (y < 0.8) {
			float k = mod(floor(u), 3.0);
			paint = k < 0.5 ? blue_color : (k < 1.5 ? red_color : ochre_color);
			painted = 1.0;
			float fu = fract(u);
			ink = max(inked(min(fu, 1.0 - fu), 0.03, aa_cell), inked(min(y, 0.8 - y), 0.03, aa_m));
		} else {
			float b = fract((y - 0.8) / 0.1);
			ink = inked(min(b, 1.0 - b) * 0.1, 0.012, aa_m);
		}
	} else if (v >= 3.5 && v < 11.0) {
		// ---------------- two rows of figures, one per 2 cells
		float rowf = floor((v - 3.5) / 3.75);
		float fx = floor(u / 2.0 + rowf * 0.5);
		vec2 q = vec2((fract(u / 2.0 + rowf * 0.5) - 0.5) * 2.0 * cell, mod(v - 3.5, 3.75) - 0.08);
		uint h = hash_u(int(fx), int(rowf), 7u);
		if ((h & 16u) != 0u) {
			q.x = -q.x; // facing left
		}
		vec3 fills;
		float d = figure(q, h, fills);
		ink = inked(d, 0.035, aa_m);
		uint hp = h >> 9u;
		vec3 c_body = (hp % 3u) == 0u ? blue_color : ((hp % 3u) == 1u ? red_color : ochre_color);
		vec3 c_head = (hp & 4u) == 0u ? red_color * 1.15 : turquoise_color;
		paint = fills.x * c_body + fills.z * c_head + fills.y * plaster_color * 1.05;
		painted = max(max(fills.x, fills.z), fills.y);
		// separator lines above/below each row
		float ry = mod(v - 3.5, 3.75);
		ink = max(ink, inked(min(ry, 3.75 - ry), 0.025, aa_m));
	} else if (v < 3.2) {
		// ---------------- big nested chevrons
		vec2 q = vec2((fract(u / 2.0) - 0.5) * 2.0 * cell, v);
		float d1 = min(sd_seg(q, vec2(-0.86, 0.0), vec2(0.0, 2.9)), sd_seg(q, vec2(0.0, 2.9), vec2(0.86, 0.0)));
		float d2 = min(sd_seg(q, vec2(-0.5, 0.0), vec2(0.0, 1.85)), sd_seg(q, vec2(0.0, 1.85), vec2(0.5, 0.0)));
		ink = max(inked(d1, 0.13, aa_m), inked(d2, 0.065, aa_m));
		float tri = abs(q.x) - 0.22 * (1.0 - q.y / 0.85);
		ink = max(ink, step(tri, 0.0) * step(q.y, 0.85));
	} else {
		// ---------------- stripes between the bands
		float y = v < 3.5 ? v - 3.2 : v - 11.0;
		float h = v < 3.5 ? 0.3 : 0.35;
		ink = inked(min(y, h - y), 0.03, aa_m);
		if (y > 0.09 && y < h - 0.09) {
			paint = red_color;
			painted = 1.0;
		}
	}

	// ---------------- wear
	vec2 surf = vec2(u * cell, v);
	float fade = fbm(surf * 0.35 + 11.0);
	paint = mix(paint, plaster_color, paint_fade * smoothstep(0.3, 0.8, fade));
	col = mix(col, paint, painted);
	col = mix(col, ink_color, ink * (0.85 + 0.15 * fade));
	float flake_n = fbm(surf * 0.55);
	float flake = smoothstep(1.0 - flaking - 0.04, 1.0 - flaking + 0.04, flake_n);
	vec3 stone = stone_color * (0.8 + 0.4 * vnoise(surf * 3.0));
	col = mix(col, stone, flake);
	// grime in the plaster grain
	col *= 0.9 + 0.2 * vnoise(surf * 9.0);
	// soot high up (torches, centuries)
	col = mix(col, col * 0.5, soot * smoothstep(soot_start, soot_end, world_pos.y));
	// sand dust: near the dunes and on every upward face
	float dust = (1.0 - smoothstep(sand_level - 0.5, sand_level + 2.5, world_pos.y)) * 0.5;
	dust = max(dust, smoothstep(0.55, 0.9, world_nrm.y) * 0.75);
	col = mix(col, sand_color * (0.85 + 0.3 * vnoise(world_pos.xz * 2.0)), dust);

	if (mode == 0) {
		// Fade subpixel pores before they shimmer. Derive relief from the
		// same grain sample, without extra texture reads or geometry.
		float detail = 1.0 - smoothstep(0.006, 0.028, aa_m);
		float grain = 0.5;
		if (detail > 0.0) {
			grain = vnoise(surf * 36.0 + fade * 2.0);
		}
		float pits = 1.0 - smoothstep(0.13, 0.31, grain);
		float height = detail * (grain - pits) * 0.004 - flake * 0.006;
		vec3 rx = cross(dFdy(VERTEX), NORMAL);
		vec3 ry = cross(NORMAL, dFdx(VERTEX));
		float det = dot(dFdx(VERTEX), rx);
		vec3 slope = rx * dFdx(height) + ry * dFdy(height);
		NORMAL = normalize(NORMAL - slope * sign(det) / max(abs(det), 1e-9));
		col *= 1.0 + detail * (0.36 * (grain - 0.5) - 0.32 * pits);
		col = mix(col, vec3(0.55, 0.005, 0.002), min(luminous, 1.0));
	}
	EMISSION = vec3(1.0, 0.012, 0.004) * luminous * tape_glow;
	ALBEDO = col;
	ROUGHNESS = roughness_value;
	SPECULAR = 0.3;
}
