shader_type spatial;
render_mode unshaded, fog_disabled;

void fragment(){
	// Repeated compute blocks with nested SRAM rows and pulsing interconnects.
	vec2 p = UV-.5;
	vec2 q = abs(p);
	vec2 cell = floor(q*12.);
	vec2 local = fract(q*12.);
	vec2 edge = min(local,1.-local);
	float seam = min(edge.x,edge.y);
	float bank = step(.18,seam);
	float stripe = .5+.5*cos(local.y*81.);
	float aa = 1.-smoothstep(.002,.012,fwidth(p.y));
	float scan = pow(max(0.,cos(dot(cell,vec2(.73,1.58))-TIME*2.)),8.);
	vec3 film = .5+.5*cos(vec3(0.,2.,4.)+dot(VIEW.xy,vec2(4.,6.))+p.x*6.+p.y*3.);
	vec3 col = vec3(.025,.038,.09)+film*(.24+.32*bank)*(.8+.2*stripe*aa);
	col += vec3(.9,.48,.15)*step(.06,seam)*(1.-step(.11,seam))*aa;
	col += vec3(.03,1.6,2.)*scan*(1.-bank);
	float r = length(p);
	float angle = atan(p.y,p.x);
	float orbit = abs(r-.26-.085*sin(angle*3.+TIME*1.6));
	col += vec3(.35,.8,2.)*.004/(orbit+.003);
	col += vec3(.1,2.,1.4)*.009/(abs(r-.11)+.004);
	ALBEDO = col;
}
