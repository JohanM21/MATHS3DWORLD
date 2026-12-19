shader_type spatial;
render_mode cull_disabled;

// A cool polished rim keeps the mouldings visible under the shade of trees.
// Jewels are marked by their violet vertex colour on the shared arch mesh.
void fragment() {
	vec3 stone = COLOR.rgb;
	float crystal = step(.67,stone.r)*step(.97,stone.b);
	float rim = pow(1.-clamp(abs(dot(NORMAL,VIEW)),0.,1.),3.);
	ALBEDO = stone*stone*.54;
	METALLIC = .38;
	ROUGHNESS = .32;
	EMISSION = stone*vec3(.055,.078,.17)+rim*vec3(.09,.12,.32)
		+crystal*vec3(.72,.18,1.9)*(.85+.25*sin(2.*TIME)+abs(NORMAL.x)*.6);
}
