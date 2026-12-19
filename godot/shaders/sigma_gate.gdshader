shader_type spatial;
render_mode unshaded;
uniform float side;
varying vec2 panel;
varying float camera_z;
void vertex(){
	camera_z = (inverse(MODELVIEW_MATRIX)*vec4(0.,0.,0.,1.)).z;
	panel=VERTEX.xy+vec2(side*2.5,0.);}
float bar(vec2 p,vec2 a,vec2 b){
	vec2 v=b-a;
	return length(p-a-v*clamp(dot(p-a,v)/dot(v,v),0.,1.));
}
void fragment(){
	// Each moving panel retains its own half of the same capital sigma.
	vec2 p=vec2(panel.x,abs(panel.y));
	float s=min(bar(p,vec2(-2.05,2.55),vec2(2.05,2.55)),bar(p,vec2(-2.05,2.55),vec2(.36,0.)));
	s=min(s,bar(p,vec2(2.05,2.55),vec2(2.05,1.98)));
	float edge=min(5.-abs(p.x),4.5-p.y);
	float line=abs(max(abs(p.x),p.y)+.38*min(abs(p.x),p.y)-3.83);
	vec3 ice=vec3(.12,.86,1.);
	float plate=max(abs(p.x),p.y)+.38*min(abs(p.x),p.y);
	vec3 col=vec3(.018,.028,.074)+vec3(.035,.05,.08)*smoothstep(3.84,4.1,plate);
	col+=ice*.21*(1.-smoothstep(.012,.036,abs(plate-3.57)));
	// Recessed diagonal vents and illuminated corner inlays.
	if(plate>4.22){
		float slot=fract((abs(p.x)-p.y)*2.5);
		col*=.38+.62*smoothstep(.2,.32,slot);
		col+=vec3(.67,.18,1.3)*(1.-smoothstep(.03,.07,abs(abs(p.x)+p.y-7.35)));
	}
	col+=ice*(.5*exp(-4.*s)+.3*exp(-5.*line)+1.4*(1.-smoothstep(.025,.05,line)));
	col+=vec3(.68,1.6,2.)*(1.-smoothstep(.19,.225,s));
	col+=ice*1.6*(1.-smoothstep(.035,.055,abs(edge-.22)));
	col*=.08+.92*smoothstep(.018,.04,abs(p.x));
	ALBEDO= camera_z < 0. ? col*.025 : col;
}
