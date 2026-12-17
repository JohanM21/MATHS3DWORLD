shader_type spatial;
render_mode unshaded, fog_disabled;
uniform vec3 charge;

void fragment(){
	// Ten independent rack controllers, each with twin turbines and a load graph.
	vec2 p = UV*vec2(10.,1.);
	float rack = floor(p.x);
	vec2 q = vec2(fract(p.x)-.5,(p.y-.5)*.49);
	vec3 col = vec3(.009,.017,.041);
	if(abs(q.x)<.31){
		q.x -= sign(q.x)*.152;
		float r = length(q);
		float a = atan(q.y,q.x);
		float blade = fract((a+r*4.+TIME*(1.+rack*.04))*1.59);
		float vent = smoothstep(.08,.15,blade)*(1.-smoothstep(.7,.88,blade));
		col += vec3(.13,.21,.33)*vent*step(r,.127);
		col += charge*(.75+.25*cos(a*3.+TIME*4.))*(1.-smoothstep(.003,.01,abs(r-.132)));
		col += vec3(.33,.45,.6)*step(r,.032);
		col += charge*step(r,.016);
	}else if(abs(q.x)<.43){
		float row = floor(q.y*32.);
		float load = .5+.45*sin(row*34.+rack+TIME*2.);
		float bar = step(fract(q.y*32.),.62)*step(abs(q.x)-.31,.11*load);
		col += mix(charge,vec3(.1,2.,1.),step(.0,q.x))*bar;
	}
	ALBEDO = col;
}
