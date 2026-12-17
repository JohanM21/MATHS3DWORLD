shader_type spatial;
render_mode unshaded, fog_disabled;

varying vec2 p;
uniform float hatch_radius = 0.;
void vertex(){
	p = VERTEX.xz;
}

float line(float d,float w){
	return 1.0-smoothstep(w,w+max(fwidth(d),0.015),abs(d));
}

void fragment(){
	if(abs(p.x)+abs(p.y)>71.0) discard;
	float r = length(p);
	if(r < hatch_radius) discard;
	float a = atan(p.y,p.x);
	vec2 q = abs(fract(p/4.0)-0.5)*4.0;
	float seam = line(min(q.x,q.y),0.025);
	vec3 ice = vec3(0.03,1.9,3.8);
	vec3 pink = vec3(4.0,0.04,0.75);
	vec3 c = vec3(0.018,0.024,0.064)*(1.0-0.8*seam);
	// Soft pools under the reactor and the eight wall pylons.
	c += ice*(0.14*exp(-r*0.17)+0.04*exp(-abs(r-19.0)*0.45));
	c += mix(pink,ice,0.5+0.5*cos(4.0*a))*pow(abs(cos(a*4.0)),24.0)*smoothstep(27.0,50.0,r)*0.16;
	float ticks = step(0.35,cos(128.0*a));
	c += ice*(line(r-19.0,0.09)+0.3*line(r-20.0,0.025)+ticks*line(r-18.2,0.36));
	c += pink*(line(r-16.8,0.14)*step(-0.74,cos(a*8.0))+line(r-6.0,0.055));
	c += ice*(line(r-5.0,0.24)*step(0.0,cos(a*12.0-TIME))+0.25*line(r-mod(TIME*4.0,19.0),0.04));
	// Approach lanes with travelling chevrons.
	float x = abs(p.x);
	if(p.y>20.0){
		c += ice*(line(x-4.0,0.065)+0.26*line(x-4.4,0.04));
		c += pink*line(mod(p.y-0.42*x+TIME*2.0,4.0)-2.0,0.13)*(1.0-smoothstep(1.3,1.6,x));
	}
	// Twin power tracks link the fabrication bays around the trial circle.
	c += mix(pink,ice,step(0.,p.x))*(line(r-26.,.055)+.33*line(r-26.5,.04));
	c += vec3(2.,.55,.03)*line(r-25.4,.15)*step(.2,cos(176.*a+TIME*2.));
	ALBEDO = c;
}
