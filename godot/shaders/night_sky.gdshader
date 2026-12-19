shader_type sky;

// =============================================================================
// Hubble-style procedural night sky (no textures).
//
//  * Stars - each layer scatters stars on a warped cube map of the sky:
//    cells are close to equal-area (within ~1.5x), stars are drawn with true
//    angular distance (always round), and each pixel only tests the 2x2 nearest
//    cells. Every layer uses its own rotated cube, so cube seams never line up.
//  * Star sizes are in SCREEN PIXELS (derivatives of EYEDIR): crisp,
//    anti-aliased points at any resolution.
//  * Sparkle stars - white-hot core, tight coloured halo, thin diffraction
//    spikes (+ faint diagonal pair on the brightest), gentle twinkle.
//  * Galaxies - hand-placed "hero" galaxies (spiral, barred, edge-on, elliptical,
//    starburst; each with its own palette) + a field of small distant galaxies.
//  * Milky Way - a band across the sky where the star field is denser (no
//    diffuse glow: it read as haze/blur).
//
// Performance notes (Intel Iris Xe, 1152x648):
//  * TIME is NOT used: reading TIME in a sky shader makes Godot re-render the
//    reflection cubemap every frame (~5 ms). The twinkle clock comes from the
//    global uniform `sky_time` (Project Settings > Shader Globals), driven by
//    scripts/sky_time.gd.
//  * The reflection/ambient cubemap only gets the plain gradient.
//
// Sharpness: stars are 1-2 px points, so keep Project Settings >
// Rendering > Scaling 3D > Scale at 1.0. A lower scale (e.g. 0.7) renders the
// sky at reduced resolution and upscales it, turning stars and galaxies into
// soft blobs. Use SMAA (Anti Aliasing > Screen Space AA = SMAA) rather than
// FXAA: FXAA smears point stars slightly; SMAA keeps them crisp.
// =============================================================================

group_uniforms Background;
uniform vec3 top_color : source_color = vec3(0.004, 0.004, 0.012);
uniform vec3 horizon_color : source_color = vec3(0.045, 0.02, 0.075); // faint dreamcore glow
uniform vec3 ground_color : source_color = vec3(0.003, 0.002, 0.01);
// Mirror the upper sky into the lower hemisphere (dir.y -> |dir.y|), so a
// see-through water/glass surface shows the EXACT reflection of the stars and
// galaxies for free (no second sky render). Used by the black sea
// (black_water.gdshader); ground_color is then unused. Set via RegionProfile.
uniform bool mirror_below_horizon = false;

group_uniforms Stars;
uniform float star_density : hint_range(0.0, 2.0) = 1.0;
uniform float star_brightness : hint_range(0.0, 4.0) = 1.0;
uniform float star_saturation : hint_range(0.0, 2.0) = 1.3;  // colour intensity of stars
uniform float star_size : hint_range(0.3, 3.0) = 1.0;        // point size, in pixels
uniform float twinkle_speed : hint_range(0.0, 5.0) = 1.0;
uniform float twinkle_depth : hint_range(0.0, 0.9) = 0.62;

group_uniforms Nebula;
uniform sampler2D eagle_nebula : source_color, filter_linear_mipmap, repeat_disable, hint_default_black;
uniform sampler2D crab_nebula : source_color, filter_linear_mipmap, repeat_disable, hint_default_black;
uniform sampler2D orion_nebula : source_color, filter_linear_mipmap, repeat_disable, hint_default_black;
uniform float nebula_brightness : hint_range(0.0, 1.0) = 0.32;
uniform float quasar_brightness : hint_range(0.0, 3.0) = 1.0;

group_uniforms ShootingStars;
uniform float meteor_interval : hint_range(8.0, 90.0) = 16.0;
uniform float meteor_brightness : hint_range(0.0, 2.0) = 1.0;

group_uniforms Sparkle;
uniform float eight_ray_twinkle : hint_range(0.0, 1.0) = 0.9;
uniform float sparkle_amount : hint_range(0.0, 2.0) = 1.0;   // how many spiked stars
uniform float spike_length : hint_range(0.0, 2.0) = 1.0;     // diffraction-spike reach

group_uniforms Galaxies;
uniform float galaxy_brightness : hint_range(0.0, 3.0) = 1.0;
uniform float galaxy_density : hint_range(0.0, 2.0) = 1.0;   // small background galaxies

group_uniforms MilkyWay;
uniform float milky_way_strength : hint_range(0.0, 2.0) = 1.0; // extra star density in the band
uniform vec3 milky_way_normal = vec3(0.85, 0.3, 0.45);         // band = great circle facing this axis
group_uniforms;

// Twinkle clock in seconds (see performance notes above).
global uniform float sky_time;

// ---------------------------------------------------------------- hashes/noise
// "Hash without sine" (D. Hoskins): stable on GPUs, no sin() precision issues.
float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

vec4 hash42(vec2 p) {
	vec4 p4 = fract(vec4(p.xyxy) * vec4(0.1031, 0.1030, 0.0973, 0.1099));
	p4 += dot(p4, p4.wzxy + 33.33);
	return fract((p4.xxyz + p4.yzzw) * p4.zywx);
}

float vnoise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash12(i);
	float b = hash12(i + vec2(1.0, 0.0));
	float c = hash12(i + vec2(0.0, 1.0));
	float d = hash12(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm2(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise2(p);
		p = p * 2.07 + vec2(3.1, -1.7);
		a *= 0.5;
	}
	return v;
}

// ---------------------------------------------------------------- helpers
// Direction from azimuth/elevation in degrees (az 0 = -Z, the default view).
// Handy for placing new hero galaxies; the built-in ones use precomputed values.
vec3 sky_dir(float az, float el) {
	float a = radians(az);
	float e = radians(el);
	return vec3(sin(a) * cos(e), sin(e), -cos(a) * cos(e));
}

// Rotation matrix around `axis` (used to give each star layer its own cube).
mat3 axis_rot(vec3 axis, float ang) {
	axis = normalize(axis);
	float s = sin(ang);
	float c = cos(ang);
	float oc = 1.0 - c;
	return mat3(
			vec3(oc * axis.x * axis.x + c, oc * axis.x * axis.y + axis.z * s, oc * axis.z * axis.x - axis.y * s),
			vec3(oc * axis.x * axis.y - axis.z * s, oc * axis.y * axis.y + c, oc * axis.y * axis.z + axis.x * s),
			vec3(oc * axis.z * axis.x + axis.y * s, oc * axis.y * axis.z - axis.x * s, oc * axis.z * axis.z + c));
}

// Tangent frame at sky point c, aligned with `up` (world up), so spikes and
// galaxy axes line up with the screen for a camera that does not roll.
void frame_at(vec3 c, vec3 up, out vec3 east, out vec3 north) {
	vec3 e = cross(up, c);
	east = dot(e, e) > 1e-8 ? normalize(e) : normalize(cross(vec3(1.0, 0.0, 0.0), c));
	north = cross(c, east);
}

// Warped cube map: direction -> (u, v in [-1,1], face 0..5). The warp
// w = g * (1.3 - 0.3|g|) on the plain cube coordinate g evens out the cell
// sizes like an equi-angular cube map, without atan/tan.
// Cells are ~1.54/N rad wide at a face centre and never < 0.6x that.
vec3 cube_coords(vec3 d) {
	vec3 a = abs(d);
	vec2 uv;
	float face;
	if (a.x >= a.y && a.x >= a.z) {
		uv = d.zy / a.x;
		face = d.x > 0.0 ? 0.0 : 1.0;
	} else if (a.y >= a.z) {
		uv = d.xz / a.y;
		face = d.y > 0.0 ? 2.0 : 3.0;
	} else {
		uv = d.xy / a.z;
		face = d.z > 0.0 ? 4.0 : 5.0;
	}
	return vec3(uv * (1.3 - 0.3 * abs(uv)), face);
}

// Inverse of cube_coords: face coords -> unit direction.
vec3 cube_dir(vec2 w, float face) {
	vec2 g = sign(w) * (1.3 - sqrt(max(1.69 - 1.2 * abs(w), 0.0))) * 1.6666667;
	vec3 d;
	if (face < 0.5) {
		d = vec3(1.0, g.y, g.x);
	} else if (face < 1.5) {
		d = vec3(-1.0, g.y, g.x);
	} else if (face < 2.5) {
		d = vec3(g.x, 1.0, g.y);
	} else if (face < 3.5) {
		d = vec3(g.x, -1.0, g.y);
	} else if (face < 4.5) {
		d = vec3(g.x, g.y, 1.0);
	} else {
		d = vec3(g.x, g.y, -1.0);
	}
	return normalize(d);
}

// Stellar colour from a 0..1 "temperature" roll: blue O/B -> white A/F ->
// yellow G -> orange K -> red M. Saturation boosted (Hubble colour look) and
// normalised to unit luminance so brightness is controlled by flux only.
vec3 star_color(float t) {
	vec3 c;
	if (t < 0.22) {
		c = mix(vec3(0.42, 0.58, 1.0), vec3(0.68, 0.80, 1.0), t / 0.22);
	} else if (t < 0.45) {
		c = mix(vec3(0.68, 0.80, 1.0), vec3(1.0, 0.98, 0.96), (t - 0.22) / 0.23);
	} else if (t < 0.62) {
		c = mix(vec3(1.0, 0.98, 0.96), vec3(1.0, 0.88, 0.68), (t - 0.45) / 0.17);
	} else if (t < 0.82) {
		c = mix(vec3(1.0, 0.88, 0.68), vec3(1.0, 0.66, 0.40), (t - 0.62) / 0.20);
	} else {
		c = mix(vec3(1.0, 0.66, 0.40), vec3(1.0, 0.44, 0.28), (t - 0.82) / 0.18);
	}
	float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
	c = max(mix(vec3(l), c, star_saturation), vec3(0.0));
	return c / max(dot(c, vec3(0.2126, 0.7152, 0.0722)), 0.05);
}

// Cell i (0..3) of the 2x2 block nearest to cell-space point c.
vec2 block_cell(vec2 c, int i) {
	return floor(c - 0.5) + vec2(float(i & 1), float(i >> 1));
}

// Hash key unique to this layer and cube face.
vec2 layer_key(float face, float seed) {
	return vec2(face * 157.0 + seed * 31.0, seed * 17.0);
}

bool on_face(vec2 cell, float N) {
	return min(cell.x, cell.y) >= 0.0 && max(cell.x, cell.y) < N;
}

// Extra random number from a cell hash (h.w is spent on the density test).
float hash_extra(vec4 h) {
	return fract(h.x * 13.7 + h.y * 29.3 + h.z * 7.1);
}

// ---------------------------------------------------------------- stars
// Faint/medium point stars on one rotated cube grid. One hash per cell:
// h.xy = position in the cell, h.z = flux, h.w = density test.
// dl: view dir in this layer's frame, cf: cube_coords(dl), N: cells per cube
// edge (cell ~ 90/N degrees), reach_px: footprint of the biggest star.
// Flux follows a power law (many faint, few bright).
vec3 star_layer(vec3 dl, vec3 cf, float N, float seed, float density, float fmin, float fmax, float fpow, float reach_px, float pix, vec3 mwn_l, float mw_boost) {
	vec2 c = (cf.xy * 0.5 + 0.5) * N;
	float cell_rad = 1.54 / N;
	// footprint in cells; /0.6 because cells shrink by up to 40% near cube corners
	float reach = min(reach_px * pix / (cell_rad * 0.6), 0.5);
	reach_px = reach * cell_rad * 0.6 / pix;
	float dens_max = density * (0.55 + mw_boost);
	vec2 key = layer_key(cf.z, seed);
	vec3 acc = vec3(0.0);
	for (int i = 0; i < 4; i++) {
		vec2 cell = block_cell(c, i);
		vec4 h = hash42(cell + key);
		if (h.w > dens_max) continue;                    // cheap early reject
		vec2 sc = cell + h.xy;
		vec2 dc = sc - c;
		if (dot(dc, dc) > reach * reach || !on_face(cell, N)) continue;
		vec3 sd = cube_dir(sc * (2.0 / N) - 1.0, cf.z);
		// thicker star field along the Milky Way band
		float s = dot(sd, mwn_l);
		if (h.w > density * (0.55 + mw_boost * exp(-s * s * 12.5))) continue;
		float dpx = length(dl - sd) / pix;               // distance in pixels
		float flux = mix(fmin, fmax, pow(h.z, fpow));
		float sig = star_size * (0.55 + 0.22 * sqrt(flux));
		float psf = exp(-0.5 * dpx * dpx / (sig * sig));
		float halo = exp(-0.18 * dpx * dpx / (star_size * star_size)) * 0.03 * smoothstep(0.8, 2.5, flux);
		acc += star_color(hash_extra(h)) * flux * (psf + halo) * smoothstep(reach_px, reach_px * 0.6, dpx);
	}
	return acc;
}

// Bright "sparkle" stars: crisp white-hot core, tight coloured halo, thin
// diffraction spikes with ~1/r falloff, gentle twinkle. diag > 0 adds the
// faint diagonal spike pair seen on the brightest stars in Webb/Hubble images.
// spike_ang: spike length (radians) of the brightest star of the layer.
vec3 bright_layer(vec3 dl, vec3 cf, vec3 up_l, float N, float seed, float density, float fmin, float fmax, float spike_ang, float diag, float pix) {
	vec2 c = (cf.xy * 0.5 + 0.5) * N;
	float cell_rad = 1.54 / N;
	float reach = 0.45;                                   // cells
	float reach_px = reach * cell_rad * 0.6 / pix;
	vec2 key = layer_key(cf.z, seed);
	vec3 acc = vec3(0.0);
	for (int i = 0; i < 4; i++) {
		vec2 cell = block_cell(c, i);
		vec4 h = hash42(cell + key);
		if (h.w > density) continue;
		vec2 sc = cell + h.xy;
		vec2 dc = sc - c;
		if (dot(dc, dc) > reach * reach || !on_face(cell, N)) continue;
		// skip stars whose glow would cross a cube edge (the next face can't draw it)
		if (min(min(sc.x, sc.y), N - max(sc.x, sc.y)) < reach) continue;
		vec3 sd = cube_dir(sc * (2.0 / N) - 1.0, cf.z);
		vec3 off = dl - sd;
		float dpx = length(off) / pix;
		if (dpx > reach_px) continue;

		float r2 = hash_extra(h);
		float flux = mix(fmin, fmax, h.z * h.z);
		// Stable per-star selection. Keep the original rhythm on quieter stars.
		float depth = mix(0.18, twinkle_depth, smoothstep(0.48, 0.80, h.x));
		float pulse = 1.0 + depth * sin(sky_time * twinkle_speed * (0.8 + r2) + h.z * 40.0);
		float ray_scale = 1.0;
		if (diag > 0.0) {
			// Each eight-ray star has a slow swell and a faster, drifting glint.
			float phase = sky_time * twinkle_speed * (1.55 + r2 * 1.25) + h.z * 40.0;
			float shimmer = 0.68 * sin(phase) + 0.32 * sin(phase * 2.37 + h.y * 19.0);
			// Deep troughs stay visible even through tonemapping. Keep the centre lit.
			pulse = 1.0 + eight_ray_twinkle * shimmer;
			ray_scale += eight_ray_twinkle * (0.42 * shimmer - 0.09);
		}
		// bright stars lean to the extremes: hot blue or cool orange
		float temp = r2 < 0.55 ? r2 * 0.42 : 0.62 + (r2 - 0.55) * 0.84;
		vec3 tint = star_color(temp);

		vec3 east;
		vec3 north;
		frame_at(sd, up_l, east, north);
		float x = dot(off, east) / pix;                   // pixels
		float y = dot(off, north) / pix;

		// Crisp core whose peak is capped (so it doesn't bloom into a soft ball);
		// the extra brightness goes into the spikes and a tight coloured halo.
		float sf = sqrt(flux);
		float sc_px = star_size * (0.75 + 0.15 * sf);
		float core = exp(-0.5 * dpx * dpx / (sc_px * sc_px));
		float sh = star_size * (1.2 + 0.35 * sf);
		float halo = exp(-0.5 * dpx * dpx / (sh * sh));
		float glow = exp(-dpx / (sh * 1.6));

		// diffraction spikes: ~0.55 px wide gaussian lines, length grows with flux
		float L = min(spike_ang * spike_length * ray_scale * sf / sqrt(fmax) / pix, reach_px * 0.9);
		float w2 = 0.3;                                   // (0.55 px)^2
		float ax = abs(x);
		float ay = abs(y);
		float spikes = exp(-0.5 * y * y / w2) * smoothstep(L, 0.0, ax) / (1.0 + 3.0 * ax / max(L, 1.0))
				+ exp(-0.5 * x * x / w2) * smoothstep(L, 0.0, ay) / (1.0 + 3.0 * ay / max(L, 1.0));
		if (diag > 0.0) {
			float u = (x + y) * 0.7071;
			float v = (x - y) * 0.7071;
			float L2 = L * 0.45;
			spikes += diag * 0.45 * (exp(-0.5 * v * v / w2) * smoothstep(L2, 0.0, abs(u))
					+ exp(-0.5 * u * u / w2) * smoothstep(L2, 0.0, abs(v)));
		}
		spikes *= 0.75 + 0.25 * sin(sky_time * twinkle_speed * 1.7 + r2 * 23.0);   // sparkle

		vec3 col = mix(tint, vec3(1.0), 0.55) * core * min(flux, 2.2)
				+ tint * (halo * 0.10 + glow * 0.02) * flux
				+ mix(tint, vec3(1.0), 0.3) * spikes * flux * 0.32;
		// Modulate after the core cap so even the brightest points can dim.
		acc += col * pulse * smoothstep(reach_px, reach_px * 0.55, dpx);
	}
	return acc;
}

// ---------------------------------------------------------------- galaxies
// Colour palettes (core, disk/arms, star-forming knots) by galaxy type.
void galaxy_palette(float h, int kind, out vec3 cc, out vec3 dc, out vec3 kc) {
	if (kind == 2) {            // elliptical: old yellow/red stars
		cc = mix(vec3(1.0, 0.93, 0.80), vec3(1.0, 0.78, 0.55), h);
		dc = mix(vec3(1.0, 0.78, 0.55), vec3(1.0, 0.58, 0.36), h);
		kc = dc;
	} else if (h < 0.34) {      // classic: gold core, blue arms, pink HII
		cc = vec3(1.0, 0.80, 0.52); dc = vec3(0.48, 0.64, 1.0); kc = vec3(1.0, 0.42, 0.72);
	} else if (h < 0.52) {      // cream core, cyan arms
		cc = vec3(1.0, 0.90, 0.74); dc = vec3(0.40, 0.84, 1.0); kc = vec3(0.75, 0.95, 1.0);
	} else if (h < 0.68) {      // orange core, violet arms
		cc = vec3(1.0, 0.68, 0.40); dc = vec3(0.70, 0.52, 1.0); kc = vec3(1.0, 0.50, 0.85);
	} else if (h < 0.82) {      // pink starburst disk
		cc = vec3(1.0, 0.90, 0.92); dc = vec3(1.0, 0.55, 0.78); kc = vec3(1.0, 0.78, 0.92);
	} else {                    // dusty red-orange (distant / old)
		cc = vec3(1.0, 0.74, 0.46); dc = vec3(1.0, 0.62, 0.40); kc = vec3(1.0, 0.85, 0.60);
	}
}

// Galaxy image in its own sky-plane coords (major axis = x, radius 1 = edge).
// kind: 0 spiral, 1 barred spiral, 2 elliptical, 3 irregular/starburst.
// incl: cos(inclination), 1 = face-on, ~0.1 = edge-on.
// detail: 0..1, fades fine structure on small galaxies (prevents shimmer).
vec3 galaxy_image(vec2 lp, int kind, float incl, float arms, float wind, vec3 cc, vec3 dc, vec3 kc, float seed, float detail) {
	float rr = length(lp);
	if (rr > 1.3) return vec3(0.0);

	if (kind == 2) {
		// Elliptical: smooth, centrally concentrated, warm halo.
		vec2 e = vec2(lp.x, lp.y / max(incl, 0.3));
		float r = length(e);
		float I = exp(-r * r / 0.0018) * 1.2 + exp(-r / 0.07) * 0.55 + exp(-r / 0.22) * 0.22 * smoothstep(1.25, 0.5, r);
		return mix(cc, dc, smoothstep(0.0, 0.6, r)) * I;
	}

	if (kind == 3) {
		// Irregular / starburst: soft lumpy blue body (no holes), pink knots.
		float env = exp(-rr * rr * 3.0);
		float body = fbm2(lp * 2.0 + seed);
		float shape = env * (0.35 + 1.1 * body * body);
		float kn = smoothstep(0.62, 0.82, fbm2(lp * 6.0 + seed * 1.7)) * env * detail;
		return dc * shape * 0.6 + kc * kn * 1.2 + cc * exp(-rr * rr / 0.012) * 0.35;
	}

	// Disk galaxies: de-project the tilted disk.
	vec2 dp = vec2(lp.x, lp.y / max(incl, 0.13));
	float r = length(dp);
	float th = atan(dp.y, dp.x);

	// Bulge is a spheroid: measured in the sky plane, only mildly flattened.
	vec2 bp = vec2(lp.x, lp.y / mix(0.55, 1.0, incl));
	float rb = length(bp);
	float bulge = exp(-rb * rb / 0.006) + 0.35 * exp(-rb / 0.04);

	// Smooth exponential disk: the arms are only brightness ripples on top of
	// it (~3x contrast, like real spirals), not isolated tubes of light.
	float disk = exp(-r / 0.22) * smoothstep(1.15, 0.6, r);

	// Logarithmic-spiral arms: main arms + fainter spurs between them,
	// noise-warped so they break into fragments. Fades out on small galaxies.
	float rin = kind == 1 ? 0.3 : 0.08;          // barred: arms start at the bar ends
	float lr = log(max(r, 0.02) / rin);
	float warp = detail > 0.01 ? (fbm2(dp * 3.0 + seed) - 0.5) * 1.6 * detail : 0.0;
	float ph = arms * (th - wind * lr) + warp;
	float main_arm = pow(0.5 + 0.5 * cos(ph), 4.0);
	float spur = pow(0.5 + 0.5 * cos(arms * 2.0 * (th - wind * 1.15 * lr) + warp * 1.7 + 1.3), 6.0) * 0.35;
	float arm_env = smoothstep(rin * 0.5, rin * 1.6, r) * smoothstep(1.05, 0.35, r);
	float arm = (main_arm + spur) * arm_env * detail;

	// Granular star clouds, pink/blue star-forming knots on the arms, and
	// dark dust lanes hugging the inner (concave) edge of the main arms.
	float gran = detail > 0.01 ? fbm2(dp * 9.0 + seed * 1.9) : 0.5;
	float knots = smoothstep(0.66, 0.85, gran) * main_arm * arm_env * detail;
	float dust = pow(0.5 + 0.5 * cos(ph + 0.9), 10.0) * arm_env * detail * smoothstep(0.08, 0.25, r);

	vec3 inner = mix(cc, dc, smoothstep(0.04, 0.4, r));
	vec3 col = inner * disk * (0.55 + 1.1 * arm * (0.7 + 0.6 * gran));
	col *= 1.0 - 0.6 * dust;
	col += kc * knots * disk * 2.5;
	if (kind == 1) {
		float bar = exp(-pow(dp.x / 0.32, 2.0) - pow(dp.y / 0.07, 2.0));
		col += mix(cc, dc, 0.2) * bar * 0.8;
	}
	col += cc * bulge * 1.3;

	// Edge-on discs: a dark dust lane slices through the mid-plane.
	float edge = smoothstep(0.35, 0.1, incl);
	if (edge > 0.0) {
		float lane = exp(-pow((lp.y + 0.012) / 0.022, 2.0)) * smoothstep(1.0, 0.15, abs(lp.x));
		col *= 1.0 - 0.85 * lane * edge;
	}
	return col;
}

// One hand-placed galaxy. center: sky direction, radius: angular radius (rad),
// pa: position angle (rad).
vec3 hero(vec3 dir, vec3 center, float radius, float pa, float incl, int kind, float arms, float wind, vec3 cc, vec3 dc, vec3 kc, float seed, float bright, float pix) {
	float cd = dot(dir, center);
	if (cd < cos(radius * 1.3)) return vec3(0.0);
	vec3 east;
	vec3 north;
	frame_at(center, vec3(0.0, 1.0, 0.0), east, north);
	vec2 sp = vec2(dot(dir, east), dot(dir, north)) / (cd * radius);
	float ca = cos(pa);
	float sa = sin(pa);
	vec2 lp = vec2(ca * sp.x + sa * sp.y, -sa * sp.x + ca * sp.y);
	float detail = smoothstep(8.0, 24.0, radius / pix);
	return galaxy_image(lp, kind, incl, arms, wind, cc, dc, kc, seed, detail) * bright;
}

// The hero galaxies. Directions are precomputed sky_dir(az, el) values (az/el
// in degrees noted on each line); keep in sync with the preview tool.
vec3 hero_galaxies(vec3 dir, float pix) {
	vec3 g = vec3(0.0);
	// 1. grand-design spiral (gold core, blue arms, pink knots) + small companion
	g += hero(dir, vec3(0.20174, 0.24192, -0.94910), 0.085, 0.6, 0.82, 0, 2.0, 2.8,    // az 12, el 14
			vec3(1.0, 0.80, 0.52), vec3(0.48, 0.64, 1.0), vec3(1.0, 0.42, 0.72), 1.3, 0.75, pix);
	g += hero(dir, vec3(0.27806, 0.30902, -0.90950), 0.02, 0.3, 0.75, 2, 2.0, 2.0,     // az 17, el 18
			vec3(1.0, 0.92, 0.78), vec3(1.0, 0.72, 0.48), vec3(1.0), 2.1, 0.8, pix);
	// 2. inclined cyan spiral (Andromeda-like)
	g += hero(dir, vec3(0.89559, 0.37461, -0.23997), 0.11, -0.5, 0.3, 0, 2.0, 3.2,     // az 75, el 22
			vec3(1.0, 0.88, 0.70), vec3(0.40, 0.80, 1.0), vec3(1.0, 0.50, 0.80), 3.7, 0.7, pix);
	// 3. edge-on disc with dust lane
	g += hero(dir, vec3(0.48063, 0.27564, 0.83248), 0.095, 0.25, 0.06, 0, 2.0, 2.4,    // az 150, el 16
			vec3(1.0, 0.78, 0.50), vec3(0.85, 0.88, 1.0), vec3(1.0, 0.60, 0.80), 5.9, 0.8, pix);
	// 4. barred spiral, violet arms
	g += hero(dir, vec3(-0.51553, 0.43837, 0.73624), 0.08, 1.1, 0.75, 1, 2.0, 2.2,     // az 215, el 26
			vec3(1.0, 0.66, 0.38), vec3(0.66, 0.52, 1.0), vec3(1.0, 0.45, 0.85), 7.3, 0.75, pix);
	// 5. giant elliptical
	g += hero(dir, vec3(-0.94482, 0.20791, 0.25317), 0.05, 0.4, 0.7, 2, 2.0, 2.0,      // az 255, el 12
			vec3(1.0, 0.90, 0.75), vec3(1.0, 0.72, 0.45), vec3(1.0), 9.1, 0.8, pix);
	// 6. blue/pink starburst
	g += hero(dir, vec3(-0.75000, 0.50000, -0.43301), 0.045, 0.0, 1.0, 3, 2.0, 2.0,    // az 300, el 30
			vec3(1.0, 0.90, 1.0), vec3(0.55, 0.70, 1.0), vec3(1.0, 0.40, 0.80), 11.3, 0.9, pix);
	// 7. pink three-armed face-on spiral
	g += hero(dir, vec3(-0.47553, 0.30902, -0.82364), 0.065, 2.0, 0.95, 0, 3.0, 2.4,   // az 330, el 18
			vec3(1.0, 0.92, 0.85), vec3(1.0, 0.55, 0.78), vec3(1.0, 0.80, 0.95), 13.7, 0.75, pix);
	// 8. barred spiral seen below the glass floor
	g += hero(dir, vec3(0.56755, -0.46947, -0.67638), 0.09, -0.8, 0.6, 1, 2.0, 2.2,    // az 40, el -28
			vec3(1.0, 0.85, 0.60), vec3(0.40, 0.84, 1.0), vec3(0.75, 0.95, 1.0), 15.1, 0.7, pix);
	return g;
}

// Field of small distant galaxies on one rotated cube grid: random type,
// size (smin..smax angular radius, rad), tilt and palette.
vec3 galaxy_layer(vec3 dl, vec3 cf, vec3 up_l, float N, float seed, float density, float smin, float smax, float pix) {
	vec2 c = (cf.xy * 0.5 + 0.5) * N;
	float cell_rad = 1.54 / N;
	vec2 key = layer_key(cf.z, seed);
	vec3 acc = vec3(0.0);
	for (int i = 0; i < 4; i++) {
		vec2 cell = block_cell(c, i);
		vec4 h = hash42(cell + key);
		if (h.w > density) continue;
		float size = mix(smin, smax, h.z * h.z * h.z);   // many small, few large
		float reach = size * 1.3 / (cell_rad * 0.6);     // cells
		vec2 sc = cell + h.xy;
		vec2 dc = sc - c;
		if (dot(dc, dc) > reach * reach || !on_face(cell, N)) continue;
		if (min(min(sc.x, sc.y), N - max(sc.x, sc.y)) < reach) continue;
		vec3 sd = cube_dir(sc * (2.0 / N) - 1.0, cf.z);
		vec3 off = dl - sd;
		if (dot(off, off) > size * size * 1.69) continue;
		vec3 east;
		vec3 north;
		frame_at(sd, up_l, east, north);
		vec2 sp = vec2(dot(off, east), dot(off, north)) / size;
		float pa = hash_extra(h) * 6.2832;
		float ca = cos(pa);
		float sa = sin(pa);
		vec2 lp = vec2(ca * sp.x + sa * sp.y, -sa * sp.x + ca * sp.y);

		vec4 g = hash42(cell + key + 9.13);
		int kind = g.x < 0.5 ? 0 : (g.x < 0.6 ? 1 : 2);     // spiral / barred / elliptical
		float incl = mix(0.1, 1.0, g.y);
		vec3 cc;
		vec3 dcol;
		vec3 kc;
		galaxy_palette(g.z, kind, cc, dcol, kc);
		float rad_px = size / pix;
		float bright = mix(0.35, 1.0, g.w);
		vec3 img;
		if (rad_px < 7.0) {
			// tiny galaxy: soft elongated smudge + nucleus, never thinner than ~1 px
			vec2 el = vec2(lp.x, lp.y / max(incl, max(0.25, 1.2 / rad_px)));
			float r2 = dot(el, el);
			float nuc = max(0.12, 0.9 / rad_px);
			img = mix(cc, dcol, 0.55) * exp(-r2 * 4.5) * 0.45 + cc * exp(-r2 / (nuc * nuc)) * 0.5;
		} else {
			img = galaxy_image(lp, kind, incl, g.w > 0.5 ? 2.0 : 3.0, mix(2.0, 3.2, h.x),
					cc, dcol, kc, h.y * 40.0 + seed, smoothstep(8.0, 24.0, rad_px));
		}
		acc += img * bright;
	}
	return acc;
}

// ---------------------------------------------------------------- main
// Preserve each photo's aspect ratio on its own tangent plane.
vec3 nebula_light(sampler2D photo, vec3 dir, vec3 center, float width, float pix, float floor_level) {
	float facing = dot(dir, center);
	if (facing < 0.82 || nebula_brightness <= 0.0) return vec3(0.0);
	vec3 east = normalize(cross(center, vec3(0.0, 1.0, 0.0)));
	vec2 size = vec2(textureSize(photo, 0));
	vec2 p = vec2(dot(dir, east), dot(dir, cross(center, east))) * size.x / (facing * width * size);
	if (max(abs(p.x), abs(p.y)) >= 1.0) return vec3(0.0);
	// Fade only the margins. Prefer fine detail while limiting shimmer at distance.
	vec2 fade = 1.0 - smoothstep(vec2(0.62), vec2(1.0), abs(p));
	float lod = max(0.0, log2(pix * size.x / (2.0 * width)) - 0.65);
	vec3 dust = textureLod(photo, p * 0.5 + 0.5, lod).rgb;
	return max(dust - vec3(floor_level), vec3(0.0)) * fade.x * fade.y * nebula_brightness;
}

// One short pass per interval across the whole sky. Jitter the timing within
// each interval so two meteors never overlap or arrive in a regular beat.
vec3 shooting_star(vec3 dir, float pix) {
	float event_id = floor(sky_time / meteor_interval);
	vec4 seed = hash42(vec2(event_id, 37.41));
	float age = sky_time - (event_id + 0.25 + 0.5 * seed.x) * meteor_interval;
	float t = age / (0.78 + 0.32 * seed.y);
	if (t <= 0.0 || t >= 1.0 || meteor_brightness <= 0.0) return vec3(0.0);

	// A fixed celestial path also follows the sky reflected in the black sea.
	float az = mod(24.0 + event_id * 137.508, 360.0);
	vec3 center = sky_dir(az, 21.0 + 29.0 * seed.z);
	float facing = dot(dir, center);
	if (facing < 0.94) return vec3(0.0);
	vec3 east = normalize(cross(center, vec3(0.0, 1.0, 0.0)));
	vec2 p = vec2(dot(dir, east), dot(dir, cross(east, center))) / facing;
	vec2 travel = normalize(vec2(seed.w < 0.5 ? -1.0 : 1.0, -0.32 - 0.65 * seed.y));
	float behind = (t - 0.5) * 0.57 - dot(p, travel);
	float side = abs(dot(p, vec2(-travel.y, travel.x)));
	float width = max(0.00072, pix * 0.62);
	if (side > width * 10.0 || behind < -width * 10.0 || behind > 0.24) return vec3(0.0);

	// White-hot point, narrow ice-blue wake and a faint violet tip.
	float r2 = (behind * behind + side * side) / (width * width);
	float tail = clamp(behind / 0.24, 0.0, 1.0);
	float y = side / width;
	float wake = smoothstep(-width, width, behind) * (1.0 - tail) * (1.0 - tail);
	vec3 streak = mix(vec3(0.66, 0.88, 1.0), vec3(0.48, 0.28, 1.0), tail);
	vec3 light = vec3(1.0, 0.96, 0.86) * 4.0 * exp(-0.38 * r2);
	light += streak * (0.42 * exp(-0.045 * r2) + wake * (1.65 * exp(-y*y) + 0.11 * exp(-0.08*y*y)));
	return light * meteor_brightness * smoothstep(0.0, 0.22, t) * (1.0 - smoothstep(0.58, 1.0, t));
}

// Project onto a tilted tangent plane only inside each object's sky patch.
vec2 sky_patch(vec3 ray, vec3 center, float radius, float tilt) {
	vec3 right = normalize(cross(center, vec3(0.0, 1.0, 0.0)));
	vec2 p = vec2(dot(ray, right), dot(ray, cross(right, center))) / (radius * dot(ray, center));
	vec2 axis = vec2(cos(tilt), sin(tilt));
	return vec2(dot(p, axis), dot(p, vec2(-axis.y, axis.x)));
}

// Turbulent gas shells, swept filaments and a pair of opposing lobes.
vec3 gas_cloud(vec3 ray, vec3 center, float tilt, int shape, vec3 outer, vec3 inner) {
	if (dot(ray, center) < 0.92 || nebula_brightness <= 0.0) return vec3(0.0);
	vec2 p = sky_patch(ray, center, 0.41, tilt);
	float edge = 1.0 - smoothstep(0.59, 1.0, length(p));
	p.y *= 1.4;
	float dust = fbm2(p * 3.5 + float(shape) * 17.0);
	vec2 q = p + 0.42 * (vec2(dust, fbm2(p * 4.0 + dust + 5.0)) - 0.47);
	float grain = fbm2(q * 22.0);
	float d = length(q) - 0.48;
	if (shape == 1) d = q.y - 0.24 * sin(4.0 * q.x);
	if (shape == 2) d = length(vec2(abs(q.x) - 0.37, q.y * 0.82)) - 0.34;
	d += 0.12 * (grain - 0.47);
	float lace = exp(-24.0 * abs(d)) + 0.45 * exp(-48.0 * abs(d + 0.10));
	vec3 gas = outer * exp(-5.0 * abs(d)) + inner * (lace + 0.23 * exp(-7.0 * dot(q,q)));
	return gas * edge * grain * grain * smoothstep(0.15, 0.63, dust) * nebula_brightness;
}

vec3 quasar(vec3 ray, vec3 center, float radius, float tilt, float pix) {
	if (dot(ray, center) < 0.975 || quasar_brightness <= 0.0) return vec3(0.0);
	vec2 p = sky_patch(ray, center, radius, tilt);
	float fade = 1.0 - smoothstep(0.65, 1.0, length(p));
	vec2 disk = p * vec2(1.0, 3.2);
	float r = length(disk);
	float h = abs(p.y);
	float width = max(pix / radius, 0.009 + 0.035 * h);
	float x = p.x / width;
	float jet = exp(-x*x) + 0.13 * exp(-0.09*x*x);
	// Occlude the receding jet where it crosses the near rim.
	if (p.y < 0.0) jet *= 0.65 * smoothstep(0.34, 0.68, r);
	vec3 light = vec3(1.1, 0.98, 1.65) * jet * (1.0 - h) * (0.8 + vnoise2(p * 41.0));
	if (r < 1.0) {
		vec2 swirl = vec2(cos(7.0*r), sin(7.0*r));
		float gas = fbm2(11.0 * vec2(dot(disk, swirl), dot(disk, vec2(-swirl.y, swirl.x))));
		float bands = 0.72 + 0.28 * cos(56.0*r + 6.0*gas);
		light += mix(vec3(1.0, 0.81, 0.52), vec3(0.52, 0.29, 0.74), r)
			* (0.3 + 6.0*gas*gas) * bands * (1.0 - smoothstep(0.18, 0.97, r));
		light += vec3(3.2, 2.9, 2.3) * exp(-25.0*r*r);
	}
	return (light + vec3(0.21, 0.14, 0.31) * exp(-6.0*dot(p,p))) * fade * quasar_brightness;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	// Keep nebulae and quasars independent of the sea's star reflection.
	vec3 ray = dir;
	if (mirror_below_horizon) {
		dir.y = abs(dir.y);
	}
	// Angular size of one screen pixel -> resolution-independent crisp stars.
	float pix = clamp(max(length(dFdx(dir)), length(dFdy(dir))), 2.0e-4, 8.0e-3);

	float t = dir.y;
	vec3 base = t > 0.0
			? mix(horizon_color, top_color, smoothstep(0.0, 0.45, t))
			: mix(horizon_color, ground_color, smoothstep(0.0, -0.45, t));
	if (AT_CUBEMAP_PASS) {
		// Reflection/ambient cubemap: just the gradient (cheap, no aliasing).
		COLOR = base;
	} else {
		vec3 col = base;
		if (ray.y >= 0.0) {
			col += nebula_light(eagle_nebula, ray, sky_dir(-6.0, 26.0), 0.22, pix, 0.009);
			col += 0.68 * nebula_light(crab_nebula, ray, sky_dir(112.0, 32.0), 0.48, pix, 0.006);
			col += 0.82 * nebula_light(orion_nebula, ray, sky_dir(248.0, 45.0), 0.37, pix, 0.022);
			col += quasar(ray, sky_dir(46.0, 24.0), 0.19, 0.42, pix);
			col += quasar(ray, sky_dir(179.0, 36.0), 0.14, -0.65, pix);
		} else {
			col += gas_cloud(ray, sky_dir(19.0, -31.0), 0.54, 0, vec3(0.2,0.38,1.1), vec3(0.28,1.8,1.6));
			col += gas_cloud(ray, sky_dir(151.0, -39.0), -0.62, 1, vec3(0.69,0.1,1.1), vec3(2.1,0.56,0.36));
			col += gas_cloud(ray, sky_dir(274.0, -29.0), 0.82, 2, vec3(0.31,0.16,1.2), vec3(1.6,0.54,1.4));
			col += quasar(ray, sky_dir(326.0, -21.0), 0.17, 0.29, pix);
		}
		vec3 mwn = normalize(milky_way_normal);
		float mw_boost = 1.2 * milky_way_strength;
		vec3 up = vec3(0.0, 1.0, 0.0);
		mat3 m;
		vec3 dl;

		// Stars: two faint layers (dense background), a medium layer and two
		// sparkle layers. Each layer = its own rotated cube grid.
		vec3 stars = vec3(0.0);
		m = axis_rot(vec3(0.21, 0.87, 0.44), 0.61);
		dl = m * dir;
		stars += star_layer(dl, cube_coords(dl), 100.0, 1.0, 0.85 * star_density, 0.02, 0.25, 3.0, 2.2, pix, m * mwn, mw_boost);
		m = axis_rot(vec3(-0.66, 0.31, 0.68), 1.13);
		dl = m * dir;
		stars += star_layer(dl, cube_coords(dl), 56.0, 2.0, 0.85 * star_density, 0.04, 1.0, 4.0, 2.8, pix, m * mwn, mw_boost);
		m = axis_rot(vec3(0.93, 0.18, -0.32), 2.71);
		dl = m * dir;
		stars += star_layer(dl, cube_coords(dl), 22.0, 4.0, 0.75 * star_density, 0.25, 2.5, 3.0, 5.0, pix, m * mwn, mw_boost * 0.5);
		m = axis_rot(vec3(-0.27, 0.62, -0.74), 0.93);
		dl = m * dir;
		stars += bright_layer(dl, cube_coords(dl), m * up, 12.0, 5.0, 0.36 * sparkle_amount, 1.5, 5.0, 0.022, 0.0, pix);
		m = axis_rot(vec3(0.38, 0.71, -0.59), 1.87);
		dl = m * dir;
		stars += bright_layer(dl, cube_coords(dl), m * up, 4.0, 6.0, 0.55 * sparkle_amount, 4.0, 12.0, 0.075, 1.0, pix);
		col += stars * star_brightness;

		// Galaxies: small distant field (two sizes) + hero galaxies.
		m = axis_rot(vec3(-0.81, -0.35, 0.47), 1.41);
		dl = m * dir;
		vec3 gal = galaxy_layer(dl, cube_coords(dl), m * up, 10.0, 7.0, 0.5 * galaxy_density, 0.006, 0.03, pix);
		m = axis_rot(vec3(0.12, -0.95, 0.29), 2.37);
		dl = m * dir;
		gal += galaxy_layer(dl, cube_coords(dl), m * up, 22.0, 8.0, 0.3 * galaxy_density, 0.002, 0.007, pix);
		gal += hero_galaxies(dir, pix);
		col += gal * galaxy_brightness;

		COLOR = col + shooting_star(dir, pix);
	}
}
