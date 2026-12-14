shader_type sky;

// Dreamcore deep-field night sky (NASA/Hubble inspired):
// multi-colour stars + diffraction-spike "sparkle" stars + small distant
// spiral/elliptical galaxies scattered over a near-black space backdrop.

uniform vec3 top_color : source_color = vec3(0.008, 0.008, 0.025);   // near-black zenith
uniform vec3 horizon_color : source_color = vec3(0.10, 0.035, 0.14); // faint dreamcore glow
uniform vec3 ground_color : source_color = vec3(0.006, 0.004, 0.018);
uniform float star_density : hint_range(0.0, 1.0) = 0.6;
uniform float star_brightness : hint_range(0.0, 5.0) = 1.4;
uniform float twinkle_speed : hint_range(0.0, 5.0) = 1.2;
uniform float sparkle_amount : hint_range(0.0, 0.5) = 0.1;   // fraction of stars that get spikes
uniform float spike_length : hint_range(0.0, 2.0) = 1.0;     // diffraction-spike reach
uniform float galaxy_brightness : hint_range(0.0, 3.0) = 1.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

vec2 hash22(vec2 p) {
	return vec2(hash21(p), hash21(p + 17.0));
}

// Map a star "temperature" roll to a plausible stellar colour (blue->white->amber->red).
vec3 star_tint(float t) {
	if (t < 0.45) return mix(vec3(0.70, 0.82, 1.0), vec3(1.0, 1.0, 1.0), t / 0.45);          // blue -> white
	if (t < 0.75) return mix(vec3(1.0, 1.0, 1.0), vec3(1.0, 0.93, 0.78), (t - 0.45) / 0.30);  // white -> warm
	if (t < 0.92) return mix(vec3(1.0, 0.86, 0.56), vec3(1.0, 0.62, 0.36), (t - 0.75) / 0.17); // amber -> orange
	return mix(vec3(1.0, 0.56, 0.36), vec3(1.0, 0.42, 0.32), (t - 0.92) / 0.08);              // orange -> red
}

// One star layer tiled over azimuth/elevation. Returns colour*brightness,
// with diffraction spikes added on the brightest stars.
vec3 star_layer(vec3 dir, float scale, float sharpness, float seed, float density) {
	float az = atan(dir.z, dir.x);
	float el = asin(clamp(dir.y, -1.0, 1.0));
	vec2 uv = vec2(az, el * 2.0) * scale + seed;
	vec2 cell = floor(uv);
	vec2 f = fract(uv) - 0.5;
	vec2 star_pos = hash22(cell + seed) - 0.5;
	vec2 v = f - star_pos * 0.85;          // offset from the star centre, in cell units
	float d = length(v);

	float roll = hash21(cell * 1.37 + seed);
	float gate = smoothstep(1.0 - density, 1.0 - density + 0.05, roll);
	if (gate <= 0.0) return vec3(0.0);

	// round core, brightness and colour vary per star
	float core = smoothstep(sharpness, 0.0, d);
	float mag = mix(0.3, 1.0, hash21(cell + seed + 3.1));
	vec3 tint = star_tint(hash21(cell * 2.7 + seed));
	vec3 col = tint * core * mag;

	// sparkle: the brightest stars get 4-point (+ faint diagonal) diffraction spikes
	float bright_roll = hash21(cell * 5.3 + seed);
	if (bright_roll > 1.0 - sparkle_amount) {
		float along = 24.0 / max(spike_length, 0.01); // lower = longer spike
		float across = 680.0;                          // higher = thinner spike
		float sx = exp(-abs(v.x) * along) * exp(-abs(v.y) * across);
		float sy = exp(-abs(v.y) * along) * exp(-abs(v.x) * across);
		vec2 vd = vec2(v.x + v.y, v.x - v.y) * 0.70711; // 45-degree set
		float sdx = exp(-abs(vd.x) * along * 1.3) * exp(-abs(vd.y) * across);
		float sdy = exp(-abs(vd.y) * along * 1.3) * exp(-abs(vd.x) * across);
		float spike = (sx + sy) + (sdx + sdy) * 0.35;
		col += tint * spike * mag * 1.4;
	}
	return col;
}

// Many tiny, faint, elongated/fuzzy distant-galaxy smudges (deep-field clutter).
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
	float ang = hash21(cell * 3.3 + seed) * 6.28318;        // random orientation
	float ca = cos(ang);
	float sa = sin(ang);
	vec2 vr = vec2(v.x * ca - v.y * sa, v.x * sa + v.y * ca);
	vr.x *= mix(1.0, 3.5, hash21(cell * 4.1 + seed));       // edge-on vs face-on elongation
	float d = length(vr);
	float smudge = exp(-d * d * 130.0);
	vec3 tint = mix(vec3(0.78, 0.84, 1.0), vec3(1.0, 0.78, 0.58), hash21(cell * 6.6 + seed));
	return tint * smudge * 0.55;
}

// Compact, realistic spiral galaxy: faint elliptical disk + spiral arms + bright core.
float spiral_galaxy(vec3 dir, vec3 center_dir, vec3 up_axis, float arms, float tightness, float scale, float incline, out float core) {
	vec3 forward = normalize(center_dir);
	vec3 right = normalize(cross(up_axis, forward));
	vec3 up = cross(forward, right);
	float z = dot(dir, forward);
	core = 0.0;
	if (z < 0.6) return 0.0;                     // only render tightly around the centre -> small on sky
	float x = dot(dir, right);
	float y = dot(dir, up);
	vec2 p = vec2(x, y) / max(z, 0.001) * scale;
	p.y /= incline;                              // tilt the disk into an ellipse
	float r = length(p);
	if (r > 1.3) return 0.0;
	float theta = atan(p.y, p.x);
	float spiral = cos(theta * arms - log(r + 0.03) * tightness);
	float arm = smoothstep(0.25, 1.0, spiral) * exp(-r * 2.6);
	float disk = exp(-r * r * 3.0) * 0.35;       // soft diffuse halo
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

	// Layered colourful star field (dense faint -> sparse bright).
	vec3 stars = vec3(0.0);
	stars += star_layer(dir, 240.0, 0.26, 0.0, star_density) * 1.0;
	stars += star_layer(dir, 150.0, 0.22, 7.0, star_density * 0.8) * 0.85;
	stars += star_layer(dir, 90.0, 0.18, 13.0, star_density * 0.5) * 0.65;
	stars += star_layer(dir, 55.0, 0.15, 23.0, star_density * 0.35) * 0.5;

	float twinkle = 0.8 + 0.2 * sin(TIME * twinkle_speed + dir.x * 60.0 + dir.z * 41.0);
	stars *= twinkle * star_brightness;

	// Distant-galaxy smudges (two densities/scales).
	vec3 gfield = vec3(0.0);
	gfield += galaxy_field(dir, 60.0, 31.0, 0.16);
	gfield += galaxy_field(dir, 38.0, 47.0, 0.11);

	// A few small, resolved spiral galaxies at fixed points on the dome.
	vec3 gal = vec3(0.0);
	float c;
	float g;
	g = spiral_galaxy(dir, normalize(vec3(0.40, 0.50, 0.75)), vec3(0.1, 1.0, 0.0), 2.0, 5.0, 11.0, 1.8, c);
	gal += mix(vec3(0.60, 0.72, 1.0), vec3(1.0, 0.90, 0.70), g) * g + vec3(1.0, 0.92, 0.76) * c * 1.2;
	g = spiral_galaxy(dir, normalize(vec3(-0.55, 0.35, -0.45)), vec3(0.0, 1.0, 0.2), 2.0, 6.5, 13.0, 1.4, c);
	gal += mix(vec3(0.70, 0.62, 1.0), vec3(1.0, 0.86, 0.70), g) * g + vec3(1.0, 0.90, 0.76) * c * 1.0;
	g = spiral_galaxy(dir, normalize(vec3(0.15, 0.22, -0.92)), vec3(0.2, 1.0, 0.1), 3.0, 5.5, 14.0, 2.2, c);
	gal += mix(vec3(0.76, 0.80, 1.0), vec3(1.0, 0.82, 0.62), g) * g + vec3(1.0, 0.90, 0.80) * c * 0.9;

	COLOR = base + stars + (gfield + gal) * galaxy_brightness;
}
