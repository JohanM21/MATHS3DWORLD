shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never;
void fragment(){
	vec2 p = UV*2.-1.;
	float r = length(p);
	float a = atan(p.y,p.x+0.00001);
	float sector = floor((a+PI)*16./PI);
	float level = 0.5+0.25*sin(sector*4.2+TIME*5.)+0.25*sin(sector*1.4-TIME*8.);
	float bars = step(0.69,r)*step(r,0.72+level*0.19)*step(0.18,fract(a*16./PI))*step(0.23,fract(r*29.));
	float arcs = step(0.25,fract(3.*a/PI+TIME*0.18))*exp(-abs(r-0.60)*115.);
	float ring = exp(-abs(r-0.94)*145.)+exp(-abs(r-0.66)*145.);
	ALBEDO = vec3(0.04,0.85,1.)*(ring*3.+0.26*exp(-r*r*5.)) + vec3(0.84,0.09,1.)*(arcs*3.+bars*1.6);
	ALPHA = 1.;
}
