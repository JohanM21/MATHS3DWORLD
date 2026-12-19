shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec3 tint : source_color = vec3(.8,.5,1.);

float line(float d, float width, float aa) {
	return 1.0-smoothstep(width-aa,width+aa,abs(d));
}

void fragment() {
	vec2 p = (UV-.5)*vec2(4.6,5.6);
	float r = length(p);
	float a = atan(p.y,p.x+.00001);
	float aa = max(fwidth(r)*.65,.002);
	float t = TIME*.48;
	// Nested orbits, a rotating eight-petal rosette and a white-hot spindle.
	float ring = line(r-1.19,.032,aa)+line(r-1.30,.009,aa)+line(r-.81,.012,aa);
	ring += line(r-1.39,.018,aa)*smoothstep(-.3,.3,cos(8.*a-t));
	ring += line(r-1.09,.042,aa)*smoothstep(.85,.99,cos(32.*a+t));
	float sector = mod(a+t*.35+PI/8.,PI/4.)-PI/8.;
	vec2 petal = vec2(cos(sector),sin(sector))*r;
	float flower = line(length(petal-vec2(.34,.26))-.42,.012,aa)
		+line(length(petal-vec2(.34,-.26))-.42,.012,aa);
	float gem = abs(p.x)*4.2+abs(p.y);
	float ray = exp(-abs(p.x)*45.)*(1.-smoothstep(1.35,2.1,abs(p.y)));
	float halo = exp(-6.*abs(r-1.2))+exp(-3.*r)+.32*exp(-abs(p.x)*9.);
	float dust = smoothstep(.96,1.,sin(a*23.+r*7.+t)*cos(32.*r-2.*t));
	float flare = ring+flower*.75+ray+line(gem,.58,aa)+dust;
	vec3 light = mix(vec3(.48,.095,1.),tint,.56+.22*cos(a*3.+t));
	vec3 veil = vec3(.058,.013,.15)+light*(.15+.09*sin(5.*a+r*12.-t));
	ALBEDO = veil+light*halo*(.86+.15*sin(t*4.))+(light+vec3(.85,.64,1.))*flare*2.;
	ALPHA = clamp(.86*(1.-smoothstep(1.13,1.25,r))+halo*.65+flare,0.,1.)
		*(1.-smoothstep(1.44,1.83,r));
}
