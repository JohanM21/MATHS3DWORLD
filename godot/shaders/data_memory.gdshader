shader_type spatial;
render_mode unshaded, fog_disabled;

void fragment(){
	// Each column clocks independently. Fade fine glyphs at a distance.
	vec2 p = UV * vec2(48., 12.);
	vec2 cell = floor(p);
	float clock = TIME * 2. + cell.x * 17.;
	float bit = step(0., sin(dot(cell, vec2(73.3, 21.7)) + floor(clock)*4.3));
	vec2 q = abs(fract(p)-.5);
	float zero = abs(length(q*vec2(1.45,1.))-.30);
	float one = max(q.x, q.y-.26);
	float aa = max(.01, fwidth(p.y)*.55);
	float ink = 1.-smoothstep(.055-aa,.055+aa,mix(zero,one,bit));
	float pulse = pow(max(0.,cos(cell.y*.51-clock*.73)),8.);
	ALBEDO = vec3(.005,.023,.04)+vec3(.08,1.65,1.25)*(.24+pulse)*ink*(1.-smoothstep(.18,.5,aa));
}
