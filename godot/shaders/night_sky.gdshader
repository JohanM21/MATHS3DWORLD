shader_type sky;

// Dreamcore deep-field night sky (real-astronomy look):
// saturated multi-colour stars, colcoured diffraction-spike "sparkle" stars,
// dense elliptical/edge-on galaxy field + spiral galaxies, faint warm nebulosity.

uniform vec3 top_color : source_color = vec3(0.006, 0.006, 0.016);
uniform vec3 horizon_color : source_color = vec3(0.05, 0.02, 0.08);
uniform vec3 ground_color : source_color = vec3(0.004, 0.003, 0.012);
uniform float star_density : hint_range(0.0, 1.0) = 0.72;
uniform float star_brightness : hint_range(0.0, 5.0) = 1.0;
uniform float twinkle_speed : hint_range(0.0, 5.0) = 1.0;
uniform float sparkle_amount : hint_range(0.0, 0.6) = 0.18; // fraction of stars with spikes
uniform float spike_length : hint_range(0.0, 2.0) = 1.0;    // diffraction-spike reach
uniform float galaxy_brightness : hint_range(0.0, 3.0) = 1.0;
uniform float galaxy_density : hint_range(0.0, 1.0) = 0.5;
uniform float nebula_strength : hint_range(0.0, 1.0) = 0.35;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

vec2 hash22(vec2 p) {
	return vec2(hash21(p), hash21(p + 17.0));
}

// Smooth value-noise for nebulosity.
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 4; i++) {
		v += amp * vnoise(p);
		p *= 2.0;
		amp *= 0.5;
	}
	return v;
}

// Discrete stellar colours -> clear diversity (blue-heavy with warm accents).
vec3 star_tint(float t) {
	if (t < 0.34) return vec3(0.40, 0.58, 1.0);  // blue
	if (t < 0.58) return vec3(0.72, 0.84, 1.0);  // blue-white
	if (t < 0.78) return vec3(1.0, 1.0, 0.98);   // white
	if (t < 0.90) return vec3(1.0, 0.80, 0.52);  // amber
	if (t < 0.97) return vec3(1.0, 0.60, 0.38);  // orange
	return vec3(1.0, 0.42, 0.33);                // red
}

// One star layer. Ordinary stars stay below the bloom threshold so their colour
// survives; rare bright stars bloom and grow colcoured diffraction spikes.
vec3 star_layer(vec3 dir, float scale, float sharpness, float seed, float density) {
	float az = atan(dir.z, dir.x);
	float el = asin(clamp(dir.y, -1.0, 1.0));
	vec2 uv = vec2(az, el * 2.0) * scale + seed;
	vec2 cell = floor(uv);
	vec2 f = fract(uv) - 0.5;
	vec2 star_pos = hash22(cell + seed) - 0.5;
	vec2 v = f - star_pos * 0.85;
	float d = length(v);

	float roll = hash21(cell * 1.37 + seed);
	float gate = smoothstep(1.0 - density, 1.0 - density + 0.04, roll);
	if (gate <= 0.0) return vec3(0.0);

	float mag = hash21(cell + seed + 3.1);                 // 0..1 apparent magnitude
	vec3 tint = star_tint(hash21(cell * 2.7 + seed));
	float core = smoothstep(sharpness, 0.0, d);

	// ordinary point, kept under ~0.75 so it reads as COLOUR, not white bloom
	vec3 col = tint * core * mix(0.15, 0.75, mag);

	// sparkle: the brightest stars bloom and get 4-point colcoured spikes
	if (hash21(cell * 5.3 + seed) > 1.0 - sparkle_amount) {
		float bb = mix(1.2, 2.4, mag);                     // > 1 -> blooms with its hue
		col += tint * core * bb * 0.55;
		float sl = (0.4 + 0.8 * mag) * spike_length;
		float along = 10.0 / max(sl, 0.05);                // lower = longer
		float across = 1000.0;                             // higher = thinner
		float sx = exp(-abs(v.x) * along) * exp(-abs(v.y) * across);
		float sy = exp(-abs(v.y) * along) * exp(-abs(v.x) * across);
		vec2 vd = vec2(v.x + v.y, v.x - v.y) * 0.70711;
		float s2 = exp(-abs(vd.x) * along * 1.7) * exp(-abs(vd.y) * across)
			+ exp(-abs(vd.y) * along * 1.7) * exp(-abs(vd.x) * across);
		float spike = (sx + sy) + s2 * 0.3;
		col += tint * spike * bb;
	}
	return col;
}

// Dense field of distant galaxies: fuzzy ellipses (face-on) through to thin
// streaks (edge-on), each with a brighter nucleus, warm-white to bluish.
vec3 galaxy_field(vec3 dir, float scale, float seed, float density) {
	float az = atan(dir.z, dir.x);
	float el = asin(clamp(dir.y, -1.0, 1.0));
	vec2 uv = vec2(az, el * 2.0) * scale + seed;
	vec2 cell = floor(uv);
	vec2 f = fract(uv) - 0.5;
	vec2 gp = hash22(cell + seed) - 0.5;

	float roll = hash21(cell * 1.9 + seed);
	float gate = smoothstep(1.0 - density, 1.0 - density + 0.04, roll);
	if (gate <= 0.0) return vec3(0.0);

	vec2 v = f - gp * 0.8;
	float ang = hash21(cell * 3.3 + seed) * 6.28318;
	float ca = cos(ang);
	float sa = sin(ang);
	vec2 vr = vec2(v.x * ca - v.y * sa, v.x * sa + v.y * ca);
	vr.x *= mix(1.1, 4.5, hash21(cell * 4.1 + seed));      // round -> edge-on streak
	float sz = mix(55.0, 150.0, hash21(cell * 5.7 + seed));// smaller = bigger galaxy
	float d2 = dot(vr, vr);
	float halo = exp(-d2 * sz);
	float nucleus = exp(-d2 * sz * 7.0);
	vec3 tint = mix(vec3(1.0, 0.94, 0.86), vec3(0.86, 0.90, 1.0), hash21(cell * 6.6 + seed));
	return tint * halo * 0.45 + vec3(1.0, 0.96, 0.9) * nucleus * 0.8;
}

// Compact spiral galaxy: faint elliptical disk + spiral arms + bright core.
float spiral_galaxy(vec3 dir, vec3 center_dir, vec3 up_axis, float arms, float tightness, float scale, float incline, out float core) {
	vec3 forward = normalize(center_dir);
	vec3 right = normalize(cross(up_axis, forward));
	vec3 up = cross(forward, right);
	float z = dot(dir, forward);
	core = 0.0;
	if (z < 0.6) return 0.0;
	float x = dot(dir, right);
	float y = dot(dir, up);
	vec2 p = vec2(x, y) / max(z, 0.001) * scale;
	p.y /= incline;
	float r = length(p);
	if (r > 1.3) return 0.0;
	float theta = atan(p.y, p.x);
	float spiral = cos(theta * arms - log(r + 0.03) * tightness);
	float arm = smoothstep(0.25, 1.0, spiral) * exp(-r * 2.6);
	float disk = exp(-r * r * 3.0) * 0.35;
	core = exp(-r * r * 55.0);
	return clamp(arm * 0.7 + disk, 0.0, 1.0);
}

void sky() {
	vec3 dir = EYEDIR;
	float t = clamp(dir.y, -1.0, 1.0);

	vec3 base;
	if (t > 0.0) {
		base = mix(horizon_color, top_color, smoothstep(0.0, 0.5, t));
	} else {
		base = mix(horizon_color, ground_color, smoothstep(0.0, -0.5, t));
	}

	// Faint warm/cool nebulosity so the void is not pure black.
	float az = atan(dir.z, dir.x);
	float el = asin(clamp(dir.y, -1.0, 1.0));
	vec2 ncoord = vec2(az, el * 2.0) * 1.6;
	float neb = fbm(ncoord + 3.0);
	neb = smoothstep(0.45, 1.0, neb);
	base += mix(vec3(0.05, 0.03, 0.06), vec3(0.09, 0.06, 0.04), fbm(ncoord * 0.7)) * neb * nebula_strength;

	// Dense colcoured star field (faint many -> bright few).
	vec3 stars = vec3(0.0);
	stars += star_layer(dir, 300.0, 0.30, 0.0, star_density) * 1.0;
	stars += star_layer(dir, 200.0, 0.26, 7.0, star_density * 0.9) * 0.9;
	stars += star_layer(dir, 130.0, 0.22, 13.0, star_density * 0.7) * 0.8;
	stars += star_layer(dir, 80.0, 0.18, 23.0, star_density * 0.5) * 0.7;
	stars += star_layer(dir, 48.0, 0.15, 31.0, star_density * 0.35) * 0.6;

	float twinkle = 0.82 + 0.18 * sin(TIME * twinkle_speed + dir.x * 60.0 + dir.z * 41.0);
	stars *= twinkle * star_brightness;

	// Distant-galaxy field (several densities/scales).
	vec3 gfield = vec3(0.0);
	gfield += galaxy_field(dir, 70.0, 31.0, galaxy_density * 0.5);
	gfield += galaxy_field(dir, 45.0, 47.0, galaxy_density * 0.4);
	gfield += galaxy_field(dir, 28.0, 59.0, galaxy_density * 0.3);

	// A few small, resolved spiral galaxies.
	vec3 gal = vec3(0.0);
	float c;
	float g;
	g = spiral_galaxy(dir, normalize(vec3(0.40, 0.50, 0.75)), vec3(0.1, 1.0, 0.0), 2.0, 5.0, 11.0, 1.8, c);
	gal += mix(vec3(0.60, 0.72, 1.0), vec3(1.0, 0.90, 0.70), g) * g + vec3(1.0, 0.92, 0.76) * c * 1.1;
	g = spiral_galaxy(dir, normalize(vec3(-0.55, 0.35, -0.45)), vec3(0.0, 1.0, 0.2), 2.0, 6.5, 13.0, 1.4, c);
	gal += mix(vec3(0.70, 0.62, 1.0), vec3(1.0, 0.86, 0.70), g) * g + vec3(1.0, 0.90, 0.76) * c * 1.0;

	COLOR = base + stars + (gfield + gal) * galaxy_brightness;
}
