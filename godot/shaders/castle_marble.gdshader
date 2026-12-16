// Polished veined marble (castle columns, chess pieces...). Applied by name
// ("Marble", "ChessWhite", "ChessBlack") via material_swap.gd — one shader,
// colours per material. Procedural 3D noise in world space: no UVs needed, and
// veins flow continuously across separate meshes.
// PERF: 3 octaves of 3D value noise; only on marble pixels.
shader_type spatial;
render_mode cull_back;

uniform vec3 base_color : source_color = vec3(0.60, 0.56, 0.66);
uniform vec3 vein_color : source_color = vec3(0.28, 0.25, 0.36);
uniform vec3 streak_color : source_color = vec3(0.86, 0.84, 0.90);
uniform float vein_scale = 0.7;
uniform float roughness : hint_range(0.0, 1.0) = 0.18;
uniform float emission_energy = 0.0;    // faint inner glow (e.g. white chess pieces)

varying vec3 world_pos;

float hash31(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float vnoise3(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash31(i), hash31(i + vec3(1, 0, 0)), f.x),
	               mix(hash31(i + vec3(0, 1, 0)), hash31(i + vec3(1, 1, 0)), f.x), f.y),
	           mix(mix(hash31(i + vec3(0, 0, 1)), hash31(i + vec3(1, 0, 1)), f.x),
	               mix(hash31(i + vec3(0, 1, 1)), hash31(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 p = world_pos * vein_scale;
	float fbm = vnoise3(p) * 0.55 + vnoise3(p * 2.1) * 0.3 + vnoise3(p * 4.3) * 0.15;
	// veins = thin bands of a warped sine; streaks = broad soft bands
	float v = abs(sin(p.y * 1.3 + p.x * 0.6 + fbm * 7.0));
	float vein = pow(1.0 - v, 9.0);
	float streak = smoothstep(0.55, 0.9, fbm);
	vec3 col = mix(base_color, streak_color, streak * 0.5);
	col = mix(col, vein_color, vein);
	ALBEDO = col;
	ROUGHNESS = roughness + vein * 0.2;
	SPECULAR = 0.7;
	EMISSION = col * emission_energy;
}
