shader_type spatial;
// Weathered limestone of the Algebra upper floor, grand staircase and Greek
// temple base ("TempleStone" in generate_greek_temple.py, swapped in by
// material_swap.gd). World-space, so one material covers every mesh:
//   horizontal faces (floor, treads, landings) -> large flagstones
//   vertical faces (risers, slab edges, crepis)  -> ashlar courses, running bond
// Per-block warm/rose tint + soft weathering patches, like sun-bleached marble
// at dusk (reference: the user's Greek temple image).

uniform vec3 stone_color : source_color = vec3(0.80, 0.74, 0.65);
uniform vec3 rose_color : source_color = vec3(0.86, 0.70, 0.66);   // some blocks lean pink
uniform vec3 mortar_color : source_color = vec3(0.46, 0.41, 0.38);
uniform vec2 block_size = vec2(1.6, 0.8);        // vertical faces: course length, height (m)
uniform vec2 paving_size = vec2(2.4, 1.6);       // horizontal faces: flagstone size (m)
uniform float joint_width = 0.03;
uniform float tint_variation = 0.16;
uniform float rose_amount : hint_range(0.0, 1.0) = 0.35;
uniform float weathering : hint_range(0.0, 1.0) = 0.25;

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
	vec3 an = abs(world_nrm);
	vec2 p;
	vec2 bs;
	if (an.y > 0.7) {
		p = world_pos.xz;
		bs = paving_size;
	} else {
		p = an.x > an.z ? world_pos.zy : world_pos.xy;
		bs = block_size;
	}
	vec2 b = p / bs;
	b.x += mod(floor(b.y), 2.0) * 0.5;          // running bond (also staggers the flagstones)
	vec2 cell = floor(b);
	vec2 f = fract(b);
	vec2 jw = joint_width / bs;
	float joint = 1.0 - smoothstep(0.0, jw.x, min(f.x, 1.0 - f.x)) * smoothstep(0.0, jw.y, min(f.y, 1.0 - f.y));

	float h = hash21(cell);
	vec3 col = mix(stone_color, rose_color, step(1.0 - rose_amount, hash21(cell + 17.0)) * 0.7);
	col *= 1.0 - tint_variation * 0.5 + h * tint_variation;
	// soft weathering patches (darker, slightly cooler) that ignore the joints
	float w = vnoise(world_pos.xz * 0.35 + world_pos.y * 0.2) * vnoise(p * 1.7);
	col = mix(col, col * vec3(0.72, 0.70, 0.74), smoothstep(0.25, 0.75, w) * weathering);

	ALBEDO = mix(col, mortar_color, joint);
	ROUGHNESS = mix(0.8, 0.95, joint);
}
