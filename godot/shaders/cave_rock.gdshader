shader_type spatial;
render_mode cull_back;
#include "res://shaders/desert_light.gdshaderinc"

uniform vec3 light_color : source_color = vec3(0.42, 0.27, 0.16);
uniform vec3 dark_color : source_color = vec3(0.12, 0.075, 0.05);
uniform float strata_height = 1.4;     // metres per layer
uniform float dark_above = 18.0;       // world y: rock darkens up to the ceiling
uniform float ceiling_y = 31.0;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.95;

varying vec3 world_pos;
varying vec3 world_nrm;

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

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	// Continuous oblique mapping avoids seams when the roof tilts.
	vec2 p = world_pos.xz + world_pos.y * vec2(0.37, -0.61);
	float roof = smoothstep(0.32, 0.8, -world_nrm.y);
	float fold = vnoise(p * 0.096);
	vec2 q = p + vec2(1.7, -1.3) * fold;
	float slab = vnoise(vec2(q.x + q.y * 0.32, q.y * 0.45) * 0.52);
	float chips = vnoise(q * 1.45);
	float grit = vnoise(p * 5.2);
	// Exposed bedding on the walls gives way to intersecting fracture
	// planes overhead. Darken undercut edges and recesses in ambient light.
	float layer = (world_pos.y + 1.3 * fold + 0.19 * chips) / strata_height;
	float bed = abs(fract(layer) - 0.5);
	float split = abs(slab - 0.49 + 0.22 * (chips - 0.5) + 0.06 * (grit - 0.5));
	float gap = mix(bed, split, roof);
	float width = max(0.012, fwidth(gap) * 0.55);
	float joint = 1.0 - smoothstep(0.0, width + 0.026, gap);
	float recess = 1.0 - smoothstep(0.0, 0.16, gap);
	float tone = 0.16 + 0.42 * fold + 0.25 * slab + 0.43 * (chips - 0.5) + 0.32 * (grit - 0.5);
	vec3 col = mix(dark_color, light_color, clamp(tone, 0.0, 1.0));
	col *= (1.0 - 0.47 * joint * smoothstep(0.22, 0.71, chips)) * (1.0 - 0.24 * recess);
	col *= 1.0 - 0.42 * smoothstep(dark_above, ceiling_y, world_pos.y);
	float height = 0.12 * slab + 0.065 * chips + 0.016 * grit - 0.065 * recess;
	vec3 rx = cross(dFdy(VERTEX), NORMAL);
	vec3 ry = cross(NORMAL, dFdx(VERTEX));
	float det = dot(dFdx(VERTEX), rx);
	NORMAL = normalize(NORMAL - (rx * dFdx(height) + ry * dFdy(height)) * sign(det) / max(abs(det), 1e-9));
	// Grazing bounced light separates the edges of overlapping sandstone beds.
	vec2 opening = nearest_opening(world_pos.xz);
	float rim = exp(-0.035 * dot(opening,opening)) * smoothstep(21.0,28.0,world_pos.y);
	float facing = dot(world_nrm, normalize(vec3(-opening.x,-1.0,-opening.y)));
	float strata = abs(fract(layer * 2.4 + chips * 0.3) - 0.5);
	float ridge = smoothstep(0.02,0.18,strata);
	col *= mix(0.72,1.14,ridge) * (0.85 + 0.65 * max(0.0,world_nrm.x));
	ALBEDO = col;
	EMISSION = col * vec3(5.5,3.2,1.3) * rim * (0.32 + max(0.0,facing));
	ROUGHNESS = roughness_value;
	SPECULAR = 0.2;
}
