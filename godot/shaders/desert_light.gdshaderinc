// Match CRACKS in generate_discrete_temple.py and the five shaft origins.
vec2 nearest_opening(vec2 p) {
	vec2 delta = p - vec2(-30.0, 311.5);
	vec2 b = p - vec2(16.0, 350.5);
	if (dot(b,b) < dot(delta,delta)) delta = b;
	b = p - vec2(44.0, 389.5);
	if (dot(b,b) < dot(delta,delta)) delta = b;
	b = p - vec2(-16.0, 415.5);
	if (dot(b,b) < dot(delta,delta)) delta = b;
	b = p - vec2(-50.0, 258.0);
	if (dot(b,b) < dot(delta,delta)) delta = b;
	return delta;
}
