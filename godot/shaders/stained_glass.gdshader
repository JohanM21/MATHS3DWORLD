// Glowing stained glass for the castle's lancet windows (−X wall) and the two
// rose windows (end walls). Applied by name ("StainedGlass") via
// material_swap.gd. Procedural, world space, no UVs:
//   * windows in a wall facing ±X: diamond quarries in the wall plane (z, y),
//     coloured per cell from a jewel palette, black lead lines;
//   * rose windows (faces ±Z): petals in polar coordinates around the rose
//     centre (rose_far / rose_near, matching generate_castle_hall.py).
// Emissive and unshaded-looking (ALBEDO dark, light from EMISSION) so it glows
// through the glow pass without real lights. Slow shimmer via TIME.
shader_type spatial;
render_mode cull_disabled, shadows_disabled;

uniform float energy = 3.2;
uniform float quarry = 0.55;            // diamond size in the lancets (m)
uniform float lead_width = 0.06;
uniform vec3 rose_far = vec3(0.0, 21.5, -49.0);   // Godot coords of the far rose centre
uniform vec3 rose_near = vec3(0.0, 20.0, 49.0);
uniform float shimmer = 0.15;

varying vec3 world_pos;
varying vec3 world_nrm;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

vec3 jewel(float h) {
	// mostly deep blue, then ruby, gold, emerald, violet (cathedral palette)
	if (h < 0.42) return vec3(0.10, 0.22, 1.00);
	if (h < 0.62) return vec3(0.95, 0.08, 0.16);
	if (h < 0.76) return vec3(1.00, 0.62, 0.12);
	if (h < 0.88) return vec3(0.10, 0.75, 0.35);
	return vec3(0.65, 0.20, 1.00);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 col;
	float lead;
	if (abs(world_nrm.z) > 0.5) {
		// rose window: polar petals + rings
		vec3 c = world_pos.z < 0.0 ? rose_far : rose_near;
		vec2 d = world_pos.xy - c.xy;
		float r = length(d);
		float a = atan(d.y, d.x) / 6.2831853 + 0.5;
		float ring = floor(r / 1.1);
		float petals = 8.0 + ring * 8.0;
		vec2 cell = vec2(floor(a * petals), ring);
		col = jewel(hash21(cell + 3.0));
		float la = abs(fract(a * petals) - 0.5) * 6.2831853 * r / petals;
		float lr = abs(fract(r / 1.1) - 0.5) * 1.1;
		lead = smoothstep(lead_width, lead_width * 0.4, min(la, lr) * 0.5);
		col *= 1.0 + smoothstep(1.2, 0.0, r) * 1.5;   // bright heart
	} else {
		// lancet: 45-degree diamond quarries in the wall plane
		vec2 p = vec2(world_pos.z, world_pos.y) / quarry;
		vec2 q = vec2(p.x + p.y, p.x - p.y) * 0.70710678;
		vec2 cell = floor(q);
		col = jewel(hash21(cell + floor(world_pos.z / 9.0) * 17.0));
		vec2 g = abs(fract(q) - 0.5);
		lead = smoothstep(0.5 - lead_width, 0.5 - lead_width * 0.4, max(g.x, g.y));
		// brighter towards the top of each window, like light pouring in
		col *= 0.75 + smoothstep(3.0, 11.0, world_pos.y) * 0.6;
	}
	float sh = 1.0 + shimmer * sin(TIME * 0.7 + world_pos.y * 0.8 + world_pos.z * 0.5);
	ALBEDO = col * 0.05;
	ROUGHNESS = 0.2;
	EMISSION = col * energy * sh * (1.0 - lead);
}
