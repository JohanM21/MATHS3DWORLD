shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
uniform float stage;
void fragment(){
	vec2 p = UV*2.-1.;
	float r = length(p);
	if(r>1.) discard;
	// The stationary exposure slit passes over successive dies as the stage moves.
	vec2 cell = fract(p*6.);
	vec2 s = abs(cell-.5);
	vec3 film = .55+.45*cos(vec3(0.,2.,4.)+p.x*4.+p.y*3.+VIEW.x*6.);
	float traces = step(.42,fract(cell.x*9.))*step(.15,cell.y);
	vec3 die = film*(.32+.34*traces+.38*step(.22,s.y));
	if(max(s.x,s.y)>.45) die = vec3(.035,.05,.12);
	float slit = abs(p.x+stage);
	ALBEDO = mix(die,vec3(.36,.64,1.),smoothstep(.96,.98,r))+vec3(2.,.42,4.)*exp(-slit*23.)*exp(-abs(p.y)*6.);
}
