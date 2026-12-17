shader_type spatial;
render_mode unshaded, cull_disabled;

// Rotate about the tangent to the sagging filament at this base pair.
// Both periods divide Godot's 3600 second clock, so rollover is seamless.
vec3 spin(vec3 p, vec3 axis, vec2 cs) {
	return p * cs.x + cross(axis, p) * cs.y + axis * dot(axis, p) * (1.0 - cs.x);
}

void vertex() {
	float phase = TIME * TAU * CUSTOM0.w;
	vec2 cs = vec2(cos(phase), sin(phase));
	VERTEX = CUSTOM0.xyz + spin(VERTEX - CUSTOM0.xyz, CUSTOM1.xyz, cs);
	NORMAL = spin(NORMAL, CUSTOM1.xyz, cs);
}

void fragment() {
	float facing = abs(dot(NORMAL, VIEW));
	float glint = pow(abs(dot(NORMAL, normalize(vec3(0.45,0.7,0.6)))), 12.0);
	vec3 silk = COLOR.rgb * (0.32 + 1.15 * facing);
	ALBEDO = silk + vec3(0.65,0.85,1.0) * (glint + 0.45 * pow(1.0 - facing, 3.0));
}
