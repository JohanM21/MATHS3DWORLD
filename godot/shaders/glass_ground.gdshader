// Giant glass "window" ground.
//
// Transparency: the floor is almost clear (low base alpha, Fresnel barely
// adds opacity) so the real procedural sky -- including all the stars drawn
// below the horizon -- shows straight through it.
//
// Reflection: a hidden SubViewport (scripts/glass_reflection.gd) renders the
// scene from a camera mirrored across the ground plane. We project each ground
// fragment into that mirror camera and read the reflected pixel. The glass
// turns mirror-like exactly where the reflected scene is bright (the player,
// lit props) and stays see-through where it's dark (empty sky) -- which is how
// a real window behaves at night: you see yourself over the dark, the stars
// through the dark. "unshaded"/"fog_disabled" keep scene lighting and fog from
// muddying the composite so the result stays clean.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, unshaded, fog_disabled, shadows_disabled;

// Reflection, fed from glass_reflection.gd each frame.
uniform sampler2D reflection_tex : hint_default_black, filter_linear;
uniform mat4 reflection_vp;

uniform float base_transparency : hint_range(0.0, 0.6) = 0.04; // lower = clearer glass
uniform float reflection_gain : hint_range(0.0, 3.0) = 1.4;    // how strongly reflections show
uniform float fresnel_power : hint_range(0.5, 8.0) = 4.0;
uniform float fresnel_opacity : hint_range(0.0, 1.0) = 0.18;   // extra mirror at grazing angles
uniform vec3 glass_tint : source_color = vec3(0.55, 0.68, 0.9);
uniform float tint_strength : hint_range(0.0, 0.5) = 0.1;
uniform float pane_spacing = 8.0;
uniform float pane_line_width : hint_range(0.0, 0.3) = 0.03;
uniform vec3 pane_line_color : source_color = vec3(0.8, 0.9, 1.0);
uniform float pane_line_alpha : hint_range(0.0, 1.0) = 0.35;
uniform float ripple_amplitude : hint_range(0.0, 0.3) = 0.02;
uniform float ripple_speed : hint_range(0.0, 2.0) = 0.3;

void vertex() {
	// Gentle breathing ripple so the glass isn't a dead-flat plane.
	float ripple = sin(VERTEX.x * 0.4 + TIME * ripple_speed)
	             * cos(VERTEX.z * 0.35 - TIME * ripple_speed * 0.7);
	VERTEX += NORMAL * ripple * ripple_amplitude;
}

void fragment() {
	vec3 nrm = normalize(NORMAL);
	float ndotv = clamp(dot(nrm, VIEW), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, fresnel_power);

	// World position, reconstructed from the view-space VERTEX.
	vec3 world_pos = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;

	// Project this fragment into the mirror camera to find its reflected pixel.
	vec4 rclip = reflection_vp * vec4(world_pos, 1.0);
	vec2 ruv = rclip.xy / max(rclip.w, 0.0001) * 0.5 + 0.5;
	ruv.y = 1.0 - ruv.y; // Godot viewport textures are y-flipped
	vec3 reflection = texture(reflection_tex, clamp(ruv, 0.0, 1.0)).rgb;

	// Thin seams between big panes so it reads as a giant window.
	vec2 grid = abs(fract(world_pos.xz / pane_spacing) - 0.5);
	float seam = 1.0 - smoothstep(0.0, pane_line_width, min(grid.x, grid.y));

	// Brightness of the reflected scene decides where glass turns mirror-like.
	float refl_lum = dot(reflection, vec3(0.299, 0.587, 0.114));
	float refl_alpha = clamp(refl_lum * reflection_gain, 0.0, 1.0);

	// Surface colour: the reflection itself, a faint cool tint, then seams.
	vec3 col = reflection + glass_tint * tint_strength;
	col = mix(col, pane_line_color, seam);
	ALBEDO = col;

	// Opacity: clear by default, opaque where the reflection is bright, a touch
	// more at grazing angles, fully along the pane seams.
	float a = base_transparency + refl_alpha + fresnel * fresnel_opacity;
	a = mix(a, pane_line_alpha, seam);
	ALPHA = clamp(a, 0.0, 1.0);
}
