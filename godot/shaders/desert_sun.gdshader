shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 color : source_color = vec3(1.0, 0.85, 0.63);
uniform float intensity = 0.48;
uniform float near_fade = 4.0;
varying float seed;
varying float visibility;

void vertex() {
	// The mesh normal carries the incident sun direction down the ribbon.
	vec3 axis = normalize(mat3(MODEL_MATRIX) * NORMAL);
	vec3 side = cross(axis, CAMERA_POSITION_WORLD - NODE_POSITION_WORLD);
	float radius = length(side);
	VERTEX += transpose(mat3(MODEL_MATRIX)) * (side / max(radius, 0.001)) * UV.y * UV2.x;
	visibility = smoothstep(0.05, 2.0, radius);
	seed = fract(dot(NODE_POSITION_WORLD.xz, vec2(0.137, 0.321))) * 37.0;
}

float noise1(float x) {
	vec2 h = fract((floor(x) + vec2(0.0, 1.0)) * 0.1031);
	h *= h + 33.33;
	h = fract(h * (h + h));
	return mix(h.x, h.y, smoothstep(0.0, 1.0, fract(x)));
}

void fragment() {
	float t = UV.x;
	float x = UV.y * 2.0;
	float edge = max(0.0, 1.0 - x*x);
	float soft = edge * edge;
	// Stationary slits of light, with slow changes in dust density.
	float u = x + seed;
	float bands = noise1(u * 5.0);
	float threads = noise1(u * 23.0);
	float dust = noise1(t * 7.0 + u * 1.4 - TIME * 0.16);
	float core = exp(-12.0 * x*x);
	float rays = 0.14 * soft + (0.25 + 0.75 * bands) * (0.6 + threads) * (0.38 * soft + core);
	float falloff = (0.28 + 1.25 * exp(-3.2*t)) * (1.0 - smoothstep(0.78, 1.0, t));
	// A compact bright neck joins the streaks at the opening.
	rays += 0.85 * exp(-15.0 * t) * soft;
	float fade = visibility * smoothstep(0.35, near_fade, -VERTEX.z);
	ALBEDO = color * intensity * rays * falloff * fade * (0.82 + 0.33 * dust);
}
