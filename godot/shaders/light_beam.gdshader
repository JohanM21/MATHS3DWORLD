// Fake volumetric light shaft (moonlight through a castle window). Drawn on
// crossed quads built by castle_moonlight.gd: UV.x runs from the window (0) to
// the floor (1), UV.y across the shaft. Additive, unshaded, no depth write,
// fades near the camera and at the shaft edges — real volumetric fog stays
// OFF for Intel Iris Xe (see CLAUDE.md, Lighting).
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 color : source_color = vec3(0.65, 0.75, 1.0);
uniform float intensity = 0.07;
uniform float near_fade = 3.0;     // metres: fade out when the camera is inside

void fragment() {
	float along = UV.x;
	float across = sin(UV.y * 3.14159265);
	float a = across * across;
	a *= smoothstep(0.0, 0.08, along) * (1.0 - along * 0.55);
	// view-space depth: -VERTEX.z = distance in front of the camera
	a *= smoothstep(0.5, near_fade, -VERTEX.z);
	ALBEDO = color * a * intensity;
}
