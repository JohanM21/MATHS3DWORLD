shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
varying float hue;
void vertex(){
	// Anchor the spectrum to the glyph so every sign carries several colours.
	hue = VERTEX.y*.62 + VERTEX.x*.29 + MODEL_MATRIX[3].x*.09 + TIME*.12;
}
void fragment(){
	ALBEDO = vec3(.18)+.55*(.5+.5*cos(6.283185*(hue+vec3(0.,.667,.333))));
}
