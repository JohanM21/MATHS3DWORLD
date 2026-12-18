// Polished gilded bronze (Lady Justice in the Algebra temple). Applied by name
// ("StatueGold", "StatueBase") via material_swap.gd.
// - Vertex colour R = ambient occlusion baked in Blender
//   (generate_lady_justice.py): crevices of folds / hair / fingers turn to a
//   darker, rougher bronze patina, raised parts stay bright polished gold.
// - Metal reflects its surroundings; under the night sky there is almost
//   nothing to reflect, so a soft warm "studio" environment is faked from the
//   reflection vector (added as emission) to keep the metal reading as gold.
// - Divine touch: warm fresnel rim + a slow sheen band drifting up the statue.
shader_type spatial;
render_mode cull_back;
#include "res://shaders/temple_light.gdshaderinc"
uniform bool temple_statue = false;

uniform vec3 gold_color : source_color = vec3(1.0, 0.74, 0.36);
uniform vec3 patina_color : source_color = vec3(0.34, 0.22, 0.11);
uniform float ao_power = 1.6;                 // contrast of the baked AO
uniform float roughness_polished : hint_range(0.0, 1.0) = 0.24;
uniform float roughness_crevice : hint_range(0.0, 1.0) = 0.55;
// fake environment seen in the metal (reflection vector -> warm gradient)
uniform vec3 env_sky : source_color = vec3(1.0, 0.86, 0.62);
uniform vec3 env_horizon : source_color = vec3(0.62, 0.42, 0.30);
uniform vec3 env_ground : source_color = vec3(0.10, 0.07, 0.10);
uniform float env_energy = 0.55;
uniform float chased_finish : hint_range(0.0,1.0) = 0.0;
// divine glow
uniform vec3 rim_color : source_color = vec3(1.0, 0.80, 0.45);
uniform float rim_energy = 0.35;
uniform float sheen_energy = 0.25;
uniform float sheen_period = 9.0;             // seconds per sweep
uniform float sheen_height = 15.0;            // metres swept, from the plinth up (statue ~13 m)

varying vec3 world_pos;
varying vec3 world_nrm;
varying float ao;
varying float obj_y;                          // height above the plinth bottom (object space, metres)

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	ao = COLOR.r;
	obj_y = VERTEX.y;
}

void fragment() {
	float a = pow(clamp(ao, 0.0, 1.0), ao_power);
	ALBEDO = mix(patina_color, gold_color, a);
	METALLIC = 1.0;
	ROUGHNESS = mix(roughness_crevice, roughness_polished, a);

	vec3 n = normalize(world_nrm);
	vec3 v = normalize(CAMERA_POSITION_WORLD - world_pos);
	vec3 r = reflect(-v, n);
	// Stair ribbons have no baked AO. Shade downward facets as tarnished bronze.
	float bronze = chased_finish * (1.0 - smoothstep(-.76,.18,n.y));
	ALBEDO = mix(ALBEDO,patina_color,bronze*.68);
	ROUGHNESS += bronze*.14;
	// warm gradient + two soft bright bands (like windows in a studio)
	vec3 env = mix(env_horizon, env_sky, smoothstep(-0.05, 0.7, r.y));
	env = mix(env_ground, env, smoothstep(-0.6, -0.05, r.y));
	// A narrow reflected light along the rail picks out the folds of each leaf.
	float glint = max(0.0,1.0-abs(abs(r.x)-.77)*9.0);
	env += chased_finish * vec3(1.35,1.22,.96) * glint * glint;
	env += env_sky * 0.9 * exp(-pow((r.y - 0.35) * 7.0, 2.0)) * (0.6 + 0.4 * r.x);
	float ndv = clamp(dot(n, v), 0.0, 1.0);
	vec3 fres = mix(ALBEDO, vec3(1.0), pow(1.0 - ndv, 5.0));       // Schlick, F0 = gold
	vec3 emit = env * fres * env_energy * mix(0.25, 1.0, a);

	float rim = pow(1.0 - ndv, 3.0);
	emit += rim_color * rim * rim_energy * a;
	float sweep = fract(TIME / sheen_period) * sheen_height - 1.0;
	float band = exp(-pow((obj_y - sweep) * 1.4, 2.0));
	emit += gold_color * band * sheen_energy * (0.3 + rim) * a;
	EMISSION = emit;
	if (temple_statue) {
		float light = roof_light(world_pos);
		EMISSION *= .09 + light*(.64 + 1.1*max(dot(n,normalize(vec3(-.13,1.,-.095))),0.));
		ALBEDO *= .15 + .85*light;
	}
}
