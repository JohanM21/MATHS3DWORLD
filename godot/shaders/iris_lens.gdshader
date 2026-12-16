shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform vec3 tint : source_color;

void fragment() {
	vec2 p = UV*2.0-1.0;
	float r = length(p);
	if (r > 1.0) discard;
	float a = atan(p.y,p.x+0.00001);
	// A dark pupil eclipses the moving caustic bands behind it.
	float wave = sin(11.0*a+TIME*0.8+r*16.0)+0.4*sin(23.0*a-TIME*1.2);
	float corona = abs(r-0.42-0.018*wave);
	float rays = pow(0.5+0.5*cos(84.0*a+wave+TIME),5.0);
	float light = exp(-corona*8.0)*(0.55+rays)+3.0*exp(-corona*78.0);
	light += 2.0*step(abs(r-0.74),0.009)*step(0.1,sin(a*6.0-TIME));
	light += step(abs(r-0.81),0.04)*step(0.26,cos(96.0*a+TIME));
	light += 2.0*exp(-abs(r-0.315)*120.0);
	ALBEDO = vec3(0.008,0.004,0.03)+light*tint+vec3(1.6)*exp(-corona*130.0);
}
