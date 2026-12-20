shader_type spatial;
render_mode specular_disabled;

// The palette carries baked contact shadows. Add a narrow coloured contour
// in the same pass, especially along the silhouette of the face.
void fragment() {
	float facing = max(dot(NORMAL, VIEW), 0.0);
	float edge = 1.0 - smoothstep(0.06, 0.24, facing);
	float rim = smoothstep(0.74, 0.93, 1.0 - facing);
	vec3 dye = COLOR.rgb * mix(vec3(1.0), vec3(0.27,0.23,0.38), edge);
	ALBEDO = dye * 0.78;
	ROUGHNESS = 0.92;
	EMISSION = dye * vec3(0.115,0.135,0.19)
		+ vec3(0.075,0.09,0.14) * rim * max(NORMAL.y,0.0) * (1.0-edge);
}

void light() {
	// Broad planes of light with soft transitions across rounded cheeks.
	float n = dot(NORMAL, LIGHT);
	float mid = smoothstep(-0.15, 0.04, n);
	float high = smoothstep(0.51, 0.68, n);
	vec3 bands = vec3(0.11,0.10,0.17) + mid * vec3(0.49,0.46,0.46) + 0.27 * high;
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * ATTENUATION * bands / PI;
}
