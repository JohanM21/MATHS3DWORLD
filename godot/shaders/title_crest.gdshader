// Title crest ornament mounted round a maths card (wing, crown, pendant or clasp
// — math_problem.gd places them; tier 2 silver, tier 3 royal gold).
// The art is ONE Blender-rendered atlas (blender/scripts/generate_title_crests.py);
// this shader only picks the part's rect and brings it to life:
//   - a light sweep gliding over the metal (view-space, so it also slides as you
//     walk past, like a real reflection),
//   - gems and enamel pulsing from the glow mask (HDR, so the glow pass blooms them),
//   - a soft tier-coloured aura from the blurred alpha (a high mip level: no extra texture),
//   - a gentle wing beat / pendant swing around the part's hinge (vertex stage),
//   - higher ranks (4 Celestial, 5 Eclipse): a halo spinning round its hinge (`spin`),
//     small ornaments circling the card (`orbit`) and rainbow-shifting enamel (`iridescence`).
//
// PERF: unshaded, no depth write, no shadows, 3 texture reads. All parts of every
// card share 2 materials (behind / in front of the card); everything per part is
// an instance uniform.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D glow_mask : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform float shine_strength = 0.45;
uniform float shine_speed = 0.32;
uniform float gem_energy = 1.4;    // extra brightness on gems at the top of a pulse
uniform float aura_strength = 0.35;
uniform float aura_lod = 3.5;      // mip level read for the aura (higher = wider, softer)
uniform float beat_speed = 1.7;

instance uniform vec4 region = vec4(0.0, 0.0, 1.0, 1.0);   // atlas rect: offset.xy, size.zw
instance uniform vec4 tint : source_color = vec4(1.0, 0.78, 0.32, 1.0); // tier colour (aura)
instance uniform float fade = 1.0;
instance uniform float highlight = 0.0;
instance uniform vec2 hinge = vec2(0.0);   // quad-local point the part rotates around
instance uniform float flap = 0.0;         // beat / swing amplitude (radians)
instance uniform float phase = 0.0;
instance uniform float spin = 0.0;         // constant rotation round the hinge (rad/s)
instance uniform vec3 orbit = vec3(0.0);   // ellipse radii x/y round the node + speed (rad/s); 0 = none
instance uniform float iridescence = 0.0;  // 1 = enamel shimmers through the spectrum

varying vec2 view_xy;

void vertex() {
	float a = flap * sin(TIME * beat_speed + phase) + spin * TIME;
	vec2 v = VERTEX.xy - hinge;
	if (orbit.z != 0.0) {
		v *= 0.85 + 0.2 * sin(TIME * 3.1 + phase * 2.0);   // orbiting ornaments twinkle in size
	}
	VERTEX.xy = hinge + vec2(v.x * cos(a) - v.y * sin(a), v.x * sin(a) + v.y * cos(a));
	float t = TIME * orbit.z + phase;
	VERTEX.xy += vec2(cos(t), sin(t)) * orbit.xy;
	view_xy = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xy;
}

void fragment() {
	vec2 uv = region.xy + UV * region.zw;
	vec4 art = texture(atlas, uv);
	float glow = texture(glow_mask, uv).r;
	float blur = textureLod(atlas, uv, aura_lod).a;

	// Diagonal light sweep, only on bright metal (not on the dark outline or gems).
	float s = fract((view_xy.x * 0.8 + view_xy.y * 0.55) * 0.4 - TIME * shine_speed);
	float band = smoothstep(0.0, 0.05, s) * (1.0 - smoothstep(0.05, 0.15, s));
	float lum = dot(art.rgb, vec3(0.3, 0.59, 0.11));
	vec3 col = art.rgb + band * shine_strength * smoothstep(0.2, 0.7, lum) * (1.0 - glow) * vec3(1.0, 0.95, 0.85);

	// Gems breathe (each card has its own phase); highlight = the player is looking at it.
	float pulse = 0.55 + 0.45 * sin(TIME * 2.4 + phase * 1.3);
	col += art.rgb * glow * gem_energy * pulse * (1.0 + highlight);

	// Iridescent enamel (glow mask ~0.3 marks enamel): a spectrum sliding with view and time.
	if (iridescence > 0.0) {
		float e = smoothstep(0.18, 0.26, glow) * (1.0 - smoothstep(0.42, 0.6, glow));
		float h = dot(view_xy, vec2(0.9, 0.6)) * 1.3 + TIME * 0.22 + phase * 0.3;
		vec3 rainbow = 0.5 + 0.5 * cos(6.2832 * (h + vec3(0.0, 0.33, 0.67)));
		col = mix(col, rainbow * (0.35 + 2.2 * lum) * (1.0 + 0.5 * pulse), e * iridescence);
	}

	float aura = blur * (1.0 - art.a) * aura_strength * (0.7 + 0.3 * pulse) * (1.0 + 0.6 * highlight);
	ALBEDO = mix(tint.rgb * 1.8, col, art.a);
	ALPHA = clamp(art.a + aura, 0.0, 1.0) * fade;
}
