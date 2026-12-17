// =============================================================================
// Black water — the Analysis region's endless still sea (modules/BlackWater.tscn)
// -----------------------------------------------------------------------------
// A dark mirror you can walk in (ankle deep), rippling at each footstep.
//
// How the reflection stays cheap (Intel Iris Xe):
//   * SKY: night_sky.gdshader runs with `mirror_below_horizon`, so the sky seen
//     THROUGH this surface (screen texture) is already the exact mirror image of
//     the stars/galaxies above -> no second sky render.
//   * GEOMETRY (temple, statue, torches, player): the planar mirror of
//     glass_reflection.gd (a SubViewport at 0.5 res, sky-less, transparent
//     background) -> reflection_tex + reflection_vp. Its alpha says where
//     geometry was drawn; elsewhere the mirrored sky shows.
//   * RIPPLES: analytic expanding ring packets (no simulation, no textures),
//     up to 16 at once, fed by scripts/region/water_ripples.gd. Their slope
//     bends both lookups (reflection + screen) and the fresnel term.
//   * Where something sits just under the surface (the flooded end of the
//     temple floor), the depth texture tells us, and it shows through instead.
// Unshaded: all light here is reflected light. Depth fog still applies.
// =============================================================================
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque, blend_mix;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;

group_uniforms Mirror; // set by glass_reflection.gd
uniform sampler2D reflection_tex : hint_default_transparent, filter_linear, repeat_disable;
uniform mat4 reflection_vp;

group_uniforms Water;
uniform vec3 water_color : source_color = vec3(0.002, 0.002, 0.006);   // the "black"
uniform float reflect_min : hint_range(0.0, 1.0) = 0.25;  // looking straight down
uniform float reflect_max : hint_range(0.0, 1.0) = 0.85;  // grazing (far away)
uniform float fresnel_power : hint_range(1.0, 10.0) = 4.0;
uniform float geometry_gain : hint_range(0.0, 3.0) = 1.0; // planar-mirror brightness
// things closer than this under the surface (metres along the view) show through
uniform float shallow_depth : hint_range(0.05, 3.0) = 0.6;
uniform float shallow_transmission : hint_range(0.0, 1.0) = 0.45;
uniform float plane_size = 2000.0;   // PlaneMesh size (m), for the edge fade
uniform float edge_fade = 1.5;       // metres of soft fade at the mesh borders
// Dry openings in the sea (e.g. the Discrete region's stair well): world-space
// rectangles (min x, min z, max x, max z) where no water is drawn. Filled by
// scripts/region/water_holes.gd, which also cuts the walkable bed under them.
uniform int hole_count = 0;
uniform vec4 holes[4];

group_uniforms Ripples; // filled by water_ripples.gd
uniform float water_time = 0.0;
uniform int ripple_count = 0;
uniform vec4 ripples[16];            // (x, z, start time, strength) in world space
uniform float ripple_speed = 0.6;    // ring front speed (m/s)
uniform float ripple_wavelength = 0.24;
uniform float ripple_life = 3.2;     // seconds
uniform float ripple_height = 0.006; // crest height (m) at strength 1
uniform float distortion = 0.35;     // sample offset (m) per unit of slope
uniform vec3 crest_color : source_color = vec3(0.55, 0.5, 0.8);
uniform float crest_strength : hint_range(0.0, 2.0) = 0.6;
group_uniforms;

uniform float flight_fade = 0.0;
varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// sum of every live ring's surface slope (d height / d xz) at p
vec2 ripple_slope(vec2 p) {
	vec2 slope = vec2(0.0);
	float k = 6.2831853 / ripple_wavelength;
	for (int i = 0; i < 16; i++) {
		if (i >= ripple_count) {
			break;
		}
		vec4 r = ripples[i];
		float age = water_time - r.z;
		if (age <= 0.0 || age > ripple_life) {
			continue;
		}
		vec2 d = p - r.xy;
		float dist = length(d);
		float front = ripple_speed * age;
		float width = 0.1 + 0.14 * age;           // the packet spreads: more rings
		float x = (dist - front) / width;
		if (abs(x) > 3.0) {
			continue;
		}
		float life = 1.0 - age / ripple_life;
		// gaussian packet, fading with age and as the ring grows (energy spreads)
		float amp = ripple_height * r.w * exp(-x * x) * life * life / (1.0 + 2.0 * front);
		// d/dr of amp * cos(k (r - front)) (dominant term)
		float ds = -amp * k * sin(k * (dist - front));
		slope += ds * d / max(dist, 0.001);
	}
	return slope;
}

vec2 screen_of(vec3 wp, mat4 view, mat4 proj) {
	vec4 c = proj * view * vec4(wp, 1.0);
	return c.xy / max(c.w, 0.0001) * 0.5 + 0.5;
}

// metres between the water surface and what the screen shows behind it at uv
float thickness_at(vec2 uv, vec3 surface_view, mat4 inv_proj) {
	float d = textureLod(depth_tex, uv, 0.0).r;
	if (d <= 0.0) {
		return 1.0e6; // sky (reversed Z: 0 = infinitely far)
	}
	vec4 v = inv_proj * vec4(uv * 2.0 - 1.0, d, 1.0);
	return (-v.z / v.w) - (-surface_view.z);
}

void fragment() {
	// no water inside a hole (the stair well's stone rim hides the cut edge)
	for (int i = 0; i < 4; i++) {
		if (i >= hole_count) {
			break;
		}
		vec4 h = holes[i];
		if (world_pos.x > h.x && world_pos.x < h.z && world_pos.z > h.y && world_pos.z < h.w) {
			discard;
		}
	}
	vec2 slope = ripple_slope(world_pos.xz);
	vec3 n = normalize(vec3(-slope.x, 1.0, -slope.y));
	vec3 v = normalize(CAMERA_POSITION_WORLD - world_pos);
	float fres = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), fresnel_power);
	float refl_k = mix(reflect_min, reflect_max, fres);

	// ripple-bent sample point, projected for both lookups
	vec3 bent = world_pos + vec3(slope.x, 0.0, slope.y) * distortion;

	// what is behind / under the surface (the mirrored sky, or the flooded floor)
	vec2 suv = clamp(SCREEN_UV + screen_of(bent, VIEW_MATRIX, PROJECTION_MATRIX)
			- screen_of(world_pos, VIEW_MATRIX, PROJECTION_MATRIX), 0.0, 1.0);
	float thick = thickness_at(suv, VERTEX, INV_PROJECTION_MATRIX);
	if (thick < 0.0) {
		// the bent sample hit something in FRONT of the water (e.g. the player's
		// legs): use the straight sample so it doesn't smear into the sea
		suv = SCREEN_UV;
		thick = thickness_at(suv, VERTEX, INV_PROJECTION_MATRIX);
	}
	vec3 behind = textureLod(screen_tex, suv, 0.0).rgb;
	float shallow = 1.0 - smoothstep(0.0, shallow_depth, thick);

	// planar mirror (geometry only; transparent where nothing was drawn)
	vec4 rclip = reflection_vp * vec4(bent, 1.0);
	vec2 ruv = rclip.xy / max(rclip.w, 0.0001) * 0.5 + 0.5;
	ruv.y = 1.0 - ruv.y;
	vec4 refl = texture(reflection_tex, clamp(ruv, 0.0, 1.0));
	float geo = min(refl.a, smoothstep(0.0, 0.02, max(refl.r, max(refl.g, refl.b))));
	vec3 geo_col = refl.rgb * geometry_gain;

	// deep: everything we see is reflection. Only the SKY seen through the
	// surface is a valid mirror image (mirror_below_horizon); submerged
	// geometry (the floor slab's face, its hanging rocks) is hidden by the
	// black water instead of showing up as a fake reflection.
	vec3 deep_bg = thick > 1.0e5 ? behind : vec3(0.0);
	vec3 deep = mix(deep_bg, geo_col, geo) * refl_k;
	// shallow: the floor shows through, plus the geometry reflection on top
	vec3 wet = behind * shallow_transmission + geo_col * geo * refl_k;
	vec3 col = mix(deep, wet, shallow) + water_color;

	// faint light caught on the ring crests
	col += crest_color * crest_strength * smoothstep(0.01, 0.12, length(slope));

	// soft borders (incl. the near edge over the void / on the temple floor)
	vec2 to_edge = min(UV, 1.0 - UV) * plane_size;
	ALBEDO = col;
	ALPHA = (1.0 - flight_fade) * smoothstep(0.0, edge_fade, min(to_edge.x, to_edge.y));
}
