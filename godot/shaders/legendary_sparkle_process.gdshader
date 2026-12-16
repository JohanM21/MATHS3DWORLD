// Particle placement for the "legendary" (hardest tier) maths cards: small
// sparkles born along the card's rim (mostly just outside it), and one big
// "shiny" glint per cycle at a random corner. Motion and the pop in/out are
// done in legendary_sparkle.gdshader from CUSTOM, so nothing is integrated here.
// start() can run on frames other than the spawn: every write is guarded by its
// RESTART_* flag, otherwise the age (CUSTOM.y) is reset to 0 again and again.
//
// CUSTOM: y = age 0..1, z = random 0..1 (size / colour / phase), w = 1 for the glint.
// PERF: a handful of particles per legendary card, trivial maths, local coords.
shader_type particles;

uniform vec2 half_size = vec2(1.0, 0.55); // card border half extents (m), set per card
uniform float rim_spread = 0.16;          // metres around the rim
uniform int glint_every = 30;             // = amount: particle 0 is the corner glint

uint hash_u(uint x) {
	x ^= x >> 16u;
	x *= 0x7feb352du;
	x ^= x >> 15u;
	x *= 0x846ca68bu;
	x ^= x >> 16u;
	return x;
}

float rnd(inout uint s) {
	s = hash_u(s);
	return float(s) * (1.0 / 4294967296.0);
}

void start() {
	uint seed = hash_u(NUMBER * 747796405u + RANDOM_SEED + INDEX * 2891336453u);
	bool glint = (INDEX % uint(max(glint_every, 1))) == 0u;
	vec3 pos;
	if (glint) {
		vec2 corner = vec2(rnd(seed) < 0.5 ? -1.0 : 1.0, rnd(seed) < 0.5 ? -1.0 : 1.0);
		pos = vec3(corner * (half_size - vec2(0.05)), 0.1);
	} else {
		// Uniform point on the rectangle's perimeter, then pushed across the rim.
		float w2 = 2.0 * half_size.x;
		float h2 = 2.0 * half_size.y;
		float t = rnd(seed) * 2.0 * (w2 + h2);
		vec2 q;
		vec2 n;
		if (t < w2) {
			q = vec2(-half_size.x + t, half_size.y); n = vec2(0.0, 1.0);
		} else if (t < w2 + h2) {
			q = vec2(half_size.x, half_size.y - (t - w2)); n = vec2(1.0, 0.0);
		} else if (t < 2.0 * w2 + h2) {
			q = vec2(half_size.x - (t - w2 - h2), -half_size.y); n = vec2(0.0, -1.0);
		} else {
			q = vec2(-half_size.x, -half_size.y + (t - 2.0 * w2 - h2)); n = vec2(-1.0, 0.0);
		}
		q += n * (rnd(seed) - 0.25) * rim_spread;
		pos = vec3(q, 0.06 + rnd(seed) * 0.06);
	}
	if (RESTART_POSITION) {
		TRANSFORM = EMISSION_TRANSFORM * mat4(
			vec4(1.0, 0.0, 0.0, 0.0), vec4(0.0, 1.0, 0.0, 0.0),
			vec4(0.0, 0.0, 1.0, 0.0), vec4(pos, 1.0));
	}
	if (RESTART_VELOCITY) {
		VELOCITY = vec3(0.0);
	}
	if (RESTART_CUSTOM) {
		CUSTOM = vec4(0.0, 0.0, rnd(seed), glint ? 1.0 : 0.0);
	}
}

void process() {
	CUSTOM.y = min(CUSTOM.y + DELTA / LIFETIME, 1.0);
	VELOCITY = vec3(0.0);
}
