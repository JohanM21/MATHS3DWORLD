// Dressed-stone (ashlar) walls of the castle hall, applied by name
// ("Plaster") via material_swap.gd. The flat plaster read as large empty
// lavender planes; staggered blocks with fine mortar joints and per-block tint
// give scale and texture for a few ALU ops. World space, no UVs: the wall
// plane is picked from the normal (side walls -> (z, y), end walls -> (x, y)).
shader_type spatial;
render_mode cull_back;

uniform vec3 stone_color : source_color = vec3(0.62, 0.57, 0.50);
uniform vec3 mortar_color : source_color = vec3(0.36, 0.32, 0.30);
uniform vec2 block_size = vec2(1.2, 0.6);   // length, height (m)
uniform float joint_width = 0.025;
uniform float tint_variation = 0.12;

varying vec3 world_pos;
varying vec3 world_nrm;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 p = abs(world_nrm.x) > 0.5 ? world_pos.zy : world_pos.xy;
	vec2 b = p / block_size;
	float row = floor(b.y);
	b.x += mod(row, 2.0) * 0.5;                 // running bond
	vec2 cell = floor(b);
	vec2 f = fract(b);
	vec2 jw = joint_width / block_size;
	float joint = 1.0 - smoothstep(0.0, jw.x, min(f.x, 1.0 - f.x)) * smoothstep(0.0, jw.y, min(f.y, 1.0 - f.y));
	float h = hash21(cell);
	vec3 col = stone_color * (1.0 - tint_variation * 0.5 + h * tint_variation);
	// slightly darker towards the floor (grime) and towards the vault (shadow)
	col *= mix(0.82, 1.0, smoothstep(0.0, 3.0, world_pos.y)) * mix(1.0, 0.85, smoothstep(9.0, 20.0, world_pos.y));
	ALBEDO = mix(col, mortar_color, joint);
	ROUGHNESS = mix(0.85, 0.95, joint);
}
