// Polished marble floor of the Algebra castle hall (scenes/regions/Algebra.tscn).
//
// All procedural, in world XZ (no textures, no UVs):
//   * diagonal cream / slate checker in the nave (the reference hall's floor),
//     a straight checker in the side aisles, a band of small diamonds between;
//   * the crimson carpet runner down the middle (|x| < carpet_half_width) with
//     gold edging — drawn here, so it costs no extra mesh or draw call;
//   * a REAL planar mirror: glass_reflection.gd renders the hall from a mirrored
//     camera into reflection_tex (same rig as the glass ground); the marble adds
//     it on top (carpet doesn't);
//   * fake moonlight pools: every floor point traces a ray back towards the
//     moon and tests whether it passes through one of the OPEN pointed windows
//     of the +X wall (analytic, no shadow map) — light-patch shapes with mullion
//     shadows for the price of a few ALU ops. Window layout uniforms must match
//     blender/scripts/generate_castle_hall.py (and castle_moonlight.gd sets the
//     moon direction/colour so beams and pools agree).
// Lit (receives the chandelier OmniLights); reflection + pools go to EMISSION.
shader_type spatial;
render_mode cull_back, depth_draw_opaque;

// --- mirror (set by glass_reflection.gd)
uniform sampler2D reflection_tex : hint_default_black, filter_linear;
uniform mat4 reflection_vp;
uniform float reflection_strength : hint_range(0.0, 2.0) = 0.32;  // was 0.55: floor read as a milky mirror
uniform float fresnel_boost : hint_range(0.0, 2.0) = 0.35;

// --- tiles
uniform vec3 tile_light : source_color = vec3(0.64, 0.60, 0.53);  // darker cream: less washed-out
uniform vec3 tile_dark : source_color = vec3(0.17, 0.18, 0.23);
uniform float tile_size = 1.3;
uniform float nave_half_width = 8.6;      // diagonal checker inside this |x|
uniform float band_width = 0.8;           // diamond band just outside it
uniform float marble_roughness : hint_range(0.0, 1.0) = 0.12;

// --- carpet
uniform float carpet_half_width = 1.6;
uniform float carpet_z_min = -49.0;
uniform float carpet_z_max = 46.5;
uniform vec3 carpet_color : source_color = vec3(0.50, 0.015, 0.13);
uniform vec3 trim_color : source_color = vec3(0.95, 0.70, 0.30);

// --- moonlight pools (windows of the +X wall)
uniform vec3 moon_dir = vec3(-0.80, -0.56, 0.20);   // direction light travels
uniform vec3 moon_color : source_color = vec3(0.65, 0.75, 1.0);
uniform float moon_strength = 1.6;
uniform float win_wall_x = 14.0;
uniform float win_first_z = -40.5;
uniform float win_spacing = 9.0;
uniform float win_count = 10.0;
uniform float win_width = 3.4;
uniform float win_sill = 3.6;
uniform float win_apex = 11.6;
uniform float win_mullion = 0.12;
uniform float win_soft = 0.18;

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

// 0..1 checker + grout factor for cell coords q.
vec2 checker(vec2 q) {
	vec2 c = floor(q);
	float chk = mod(c.x + c.y, 2.0);
	vec2 g = abs(fract(q) - 0.5);
	float grout = smoothstep(0.47, 0.495, max(g.x, g.y));
	return vec2(chk, grout);
}

// Light passing through one open window of the +X wall, for floor point p.
float window_light(vec3 p) {
	vec3 d = normalize(moon_dir);
	if (d.x > -0.01) return 0.0;
	float t = (p.x - win_wall_x) / d.x;          // > 0 when p is inside the hall
	if (t <= 0.0) return 0.0;
	vec3 q = p - d * t;                         // where the ray crosses the wall
	float k = floor((q.z - win_first_z) / win_spacing + 0.5);
	if (k < 0.0 || k > win_count - 1.0) return 0.0;
	float u = abs(q.z - (win_first_z + k * win_spacing));
	float y = q.y;
	float hw = win_width * 0.5;
	float spring = win_apex - win_width * 0.8660254;
	float dist = min(hw - u, y - win_sill);
	if (y > spring) {
		// equilateral pointed head: (|u| + w/2)^2 + (y - spring)^2 < w^2
		dist = min(dist, win_width - length(vec2(u + hw, y - spring)));
	}
	float lit = smoothstep(0.0, win_soft, dist);
	lit *= smoothstep(win_mullion, win_mullion + win_soft * 0.6, u);   // mullion shadow
	return lit;
}

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 xz = world_pos.xz;
	float ax = abs(xz.x);

	// --- marble tiles
	vec3 col;
	float grout;
	float veins = vnoise(xz * 1.7) * 0.6 + vnoise(xz * 5.3) * 0.4;
	if (ax < nave_half_width) {
		// diagonal (45 deg) checker
		vec2 r = vec2(xz.x + xz.y, xz.y - xz.x) * 0.70710678 / tile_size;
		vec2 c = checker(r);
		col = mix(tile_light, tile_dark, c.x);
		grout = c.y;
	} else if (ax < nave_half_width + band_width) {
		// narrow band of small diamonds, dark border lines
		float bu = (ax - nave_half_width) / band_width;
		vec2 r = vec2(xz.y / (band_width * 0.5) + bu * 2.0, xz.y / (band_width * 0.5) - bu * 2.0);
		vec2 c = checker(r * 0.70710678);
		col = mix(tile_dark * 0.55, tile_light, c.x);
		float edge = smoothstep(0.08, 0.0, min(bu, 1.0 - bu));
		col = mix(col, tile_dark * 0.4, edge);
		grout = 0.0;
	} else {
		vec2 c = checker(xz / tile_size);
		col = mix(tile_light * 0.92, tile_dark * 1.1, c.x);
		grout = c.y;
	}
	col *= 0.86 + veins * 0.28;
	col = mix(col, col * 0.55, grout);
	float rough = marble_roughness + grout * 0.5;
	float refl_amount = reflection_strength * (1.0 - grout * 0.7);

	// --- carpet runner (no mirror on fabric)
	bool on_carpet = ax < carpet_half_width && xz.y > carpet_z_min && xz.y < carpet_z_max;
	if (on_carpet) {
		float fiber = vnoise(xz * vec2(40.0, 8.0)) * 0.12;
		col = carpet_color * (0.9 + fiber);
		float trim = smoothstep(carpet_half_width - 0.17, carpet_half_width - 0.15, ax)
		           * (1.0 - smoothstep(carpet_half_width - 0.05, carpet_half_width - 0.03, ax));
		float inner = smoothstep(carpet_half_width - 0.32, carpet_half_width - 0.30, ax)
		            * (1.0 - smoothstep(carpet_half_width - 0.27, carpet_half_width - 0.25, ax));
		col = mix(col, trim_color, max(trim, inner * 0.7));
		rough = 0.92;
		refl_amount = 0.0;
	}

	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = 0.6;

	// --- planar mirror (same projection as glass_ground.gdshader)
	vec3 emission = vec3(0.0);
	if (refl_amount > 0.0) {
		vec4 rclip = reflection_vp * vec4(world_pos, 1.0);
		vec2 ruv = rclip.xy / max(rclip.w, 0.0001) * 0.5 + 0.5;
		ruv.y = 1.0 - ruv.y;
		vec3 refl = texture(reflection_tex, clamp(ruv, 0.0, 1.0)).rgb;
		float fres = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 4.0);
		emission += refl * refl_amount * (1.0 + fres * fresnel_boost * 3.0);
	}

	// --- moonlight through the open windows
	emission += col * moon_color * window_light(world_pos) * moon_strength;
	EMISSION = emission;
}
