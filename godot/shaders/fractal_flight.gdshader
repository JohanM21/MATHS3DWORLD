shader_type canvas_item;
render_mode unshaded;

uniform vec3 eye;
uniform mat3 orientation;
uniform vec2 lens;

// The long modulation repeats after 32 chambers. Keep every angular
// frequency integral so the field is continuous when the player wraps.
vec3 field(vec3 p) {
	vec3 phase = p * (TAU / 64.0);
	float tide = sin(dot(phase, vec3(2.0, -3.0, 5.0)));
	float curl = sin(dot(phase, vec3(5.0, 3.0, 9.0)));
	float petal = sin(dot(phase, vec3(3.0, 1.0, -2.0)));
	vec2 radial = mod(p.xy, 2.0) - 1.0;
	float twist = 0.72 * sin(p.z * PI) + curl * 0.82;
	float angle = twist * max(0.0, 1.0 - dot(radial, radial));
	vec2 cs = vec2(cos(angle), sin(angle));
	p.xy = 1.0 + mat2(cs, vec2(-cs.y,cs.x)) * radial;
	float scale = 1.0;
	float trap = 2.0;
	float ridge = 1.0;
	for (int i = 0; i < 8; i++) {
		p = mod(p + 1.0, 2.0) - 1.0;
		float r = max(dot(p,p), 0.001);
		trap = min(trap, r);
		// Track the diagonal seams in the first few levels of the orbit.
		if (i < 5) { ridge = min(ridge, abs(abs(p.x) - abs(p.y))); }
		float k = max(1.0, (1.24 + 0.135 * tide) / r);
		p *= k;
		// Fold the second generation around a rotating mirror plane.
		// Absolute coordinates agree on both sides of each periodic seam.
		if (i == 1) {
			p = abs(p);
			float a = 0.65 * petal;
			vec2 m = vec2(cos(a), sin(a));
			p.yz = mat2(m,vec2(-m.y,m.x)) * p.yz;
		}
		scale *= k;
	}
	return vec3(0.52 * length(p.xy) / scale, trap, ridge);
}

// Sample at the pixel footprint so distant detail doesn't glitter.
vec3 normal_at(vec3 p, float h) {
	vec2 e = vec2(h, -h);
	vec3 grad = e.xyy * field(p + e.xyy).x + e.yyx * field(p + e.yyx).x
	          + e.yxy * field(p + e.yxy).x + e.xxx * field(p + e.xxx).x;
	return grad * inversesqrt(max(1e-24, dot(grad, grad)));
}

// A Julia sky is only visible through the deepest holes. The viewing
// direction fixes the sky to the world while the nearer folds show parallax.
vec3 julia_sky(vec3 ray) {
	vec2 z = ray.xy * (1.4 + 0.25 * ray.z);
	vec2 c = vec2(-0.8, 0.156);
	float steps = 0.0;
	float r2 = 0.0;
	for (int i = 0; i < 48; i++) {
		z = vec2(z.x*z.x - z.y*z.y, 2.0*z.x*z.y) + c;
		r2 = dot(z,z);
		if (r2 > 64.0) { break; }
		steps += 1.0;
	}
	float smooth_iter = steps - log2(log(max(r2, 64.0)) * 0.5);
	float ring = 0.5 + 0.5 * cos(smooth_iter * 1.15);
	vec3 sun = mix(vec3(0.43,0.16,0.065),vec3(1.0,0.72,0.24),ring);
	sun += vec3(0.2,0.32,0.54) * pow(ring, 8.0);
	sun *= 0.54 + 0.46 * smoothstep(1.0, 7.0, smooth_iter);
	return mix(sun, vec3(0.014,0.025,0.135), smoothstep(17.0,47.0,smooth_iter));
}

void fragment() {
	vec2 xy = (UV * 2.0 - 1.0) * lens;
	vec3 ray = orientation * normalize(vec3(xy.x, -xy.y, -1.0));
	vec3 origin = eye + vec3(0.93, 0.94, 0.36);
	float t = 0.075;
	float steps = 0.0;
	vec3 f = vec3(0.0);
	float glow = 0.0;
	float eps = 0.0;
	for (int i = 0; i < 48; i++) {
		f = field(origin + t * ray);
		eps = t * 0.0018;
		glow += min(1.0, eps / max(f.x, 0.00001));
		if (f.x < eps || t > 5.0) { break; }
		t += f.x;
		steps += 1.0;
	}
	vec3 pos = origin + ray * t;
	float band = 0.5 + 0.5 * cos(8.0 * log(0.03 + f.y));
	float gold = smoothstep(0.65,0.96,f.y);
	float lace = 1.0 - smoothstep(0.001, 0.012, f.z);
	vec3 col = mix(vec3(0.025,0.042,0.24), vec3(0.14,0.66,1.0), band);
	col = mix(col, vec3(1.0,0.48,0.045), gold);
	col += vec3(0.44,0.55,0.68) * smoothstep(0.92,1.0,band);
	col = mix(col, vec3(1.0,0.74,0.34), 0.68 * lace);
	if (f.x < eps) {
		vec3 n = normal_at(pos, eps * 0.82);
		float light = max(0.0, dot(n, vec3(0.45,0.8,-0.39)));
		float rim = pow(1.0 - clamp(abs(dot(n,ray)), 0.0, 1.0), 2.0);
		col *= 0.56 + 0.68 * light;
		col += rim * mix(vec3(0.28,0.58,0.94), vec3(1.0,0.79,0.28), gold);
	}
	col *= exp(-0.072 * steps) * 1.42;
	col += vec3(0.009,0.022,0.046) * min(glow, 4.0);
	if (t > 2.5) {
		col = mix(col, julia_sky(ray), smoothstep(2.5, 5.0, t) * 0.76);
	}
	col *= smoothstep(0.075,0.17,t) * 0.85 + 0.15;
	COLOR = vec4(col, 1.0);
}
