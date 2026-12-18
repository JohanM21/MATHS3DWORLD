shader_type spatial;
#include "res://shaders/temple_light.gdshaderinc"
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
// Algebra only. Keep the original dusk finish for the Discrete region.
uniform bool sunlit = false;
uniform bool carved = false;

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
	if (sunlit) {
		vec3 n = normalize(world_nrm);
		// Continuous mineral layers across mouldings, with no masonry grid on carved stone.
		vec2 q = world_pos.xz + world_pos.y * vec2(.63, -.87);
		float cloud = vnoise(q * .41);
		float fleck = vnoise(q * 5.3);
		float grain = mix(vnoise(q * 54.0), .5, smoothstep(.008,.04,length(fwidth(q))));
		float strata = vnoise(q * vec2(.57, 2.8) + cloud * 3.2 + fleck * .18);
		float vein = 1.0 - smoothstep(.0,.066,abs(strata-.48));
		float patina = .45 * cloud + .2 * fleck + (carved ? .08 : .26 * h);
		vec3 marble = mix(vec3(.94,.815,.605), vec3(.54,.32,.135), patina);
		marble *= .94 + .12 * grain - .105 * vein;
		// Filter narrow joints over a pixel footprint at shallow camera angles.
		vec2 footprint = max(fwidth(p), vec2(joint_width));
		vec2 distance_to_edge = min(f, 1.0-f) * bs;
		vec2 seams = (1.0-smoothstep(vec2(0.0),footprint,distance_to_edge)) * joint_width / footprint;
		float seam = carved ? 0.0 : max(seams.x,seams.y);
		marble *= 1.0 - .68 * seam;
		// Match the direction of the caryatids' sunlight without lighting the hall.
		float sun = max(dot(n,normalize(vec3(-.6,.72,-.45))),0.0);
		vec3 sky = vec3(.27,.225,.165) * (1.0 + .24 * n.y);
		// Ochre bounce from the paving catches the underside of each cornice.
		sky += vec3(.16,.095,.035) * max(-n.y,0.0);
		EMISSION = marble * (sky + vec3(.89,.755,.56) * sun);
		ALBEDO = marble * .30;
		// Keep the exterior stairs bright. Inside, only the breach admits direct light.
		vec2 walls = abs(world_pos.xz - vec2(0.,6.)) - vec2(18.2,36.4);
		float interior = (1.-smoothstep(0.,2.,max(walls.x,walls.y))) * step(33.9,world_pos.y);
		float lit = roof_light(world_pos)*max(dot(n,normalize(vec3(-.13,1.,-.095))),0.);
		EMISSION = mix(EMISSION,marble*(vec3(.046,.057,.091)+vec3(2.6,2.1,1.46)*lit),interior);
		ALBEDO *= 1.-.84*interior;
		// Deeper recesses see less bounce than the projecting mouldings.
		if (world_pos.y > 62.3 && n.y < .8) {
			float relief = clamp((63.05-world_pos.y)*1.6,0.,1.);
			vec3 bounce = vec3(.043,.052,.086)*(.33+1.6*relief);
			bounce += vec3(.115,.083,.05)*max(0.,dot(n,normalize(vec3(-world_pos.x,-9.,6.-world_pos.z))));
			EMISSION = marble*bounce;
			ALBEDO = marble*.025;
		}
		ROUGHNESS = .67 + .13 * fleck + .12 * seam;
	}
}
