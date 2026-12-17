shader_type spatial;
render_mode unshaded, fog_disabled;
uniform vec3 substrate;
uniform bool circuit_board = false;
varying vec3 local;
void vertex(){
	local = VERTEX;
}
void fragment(){
	// Approximate long strip lights reflected by brushed metal and bevelled edges.
	vec3 r = reflect(-VIEW,NORMAL);
	vec2 edge = min(UV,1.-UV);
	float bevel = 1.-smoothstep(.0,.045,min(edge.x,edge.y));
	float key = pow(max(0.,dot(r,normalize(vec3(-.4,.62,.7)))),10.);
	float band = pow(max(0.,1.-abs(r.y+.35)),12.);
	float rim = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
	vec3 col = substrate*(.48+.38*NORMAL.y+.25*NORMAL.z+key+band);
	col += vec3(.32,.54,.73)*(rim*.35+bevel*.25+key*.55+band*.36);
	if(circuit_board){
		vec2 p = abs(local.xy);
		float u = (p.y+clamp(p.x-.15,0.,.12))*96.;
		float route = 1.-smoothstep(.07,.12+fwidth(u),abs(fract(u)-.5));
		float signal = pow(max(0.,cos(p.x*23.-TIME*3.+floor(u))),12.);
		col += route*(vec3(.29,.16,.05)+vec3(.02,.84,.72)*signal)*(1.-smoothstep(.3,1.,fwidth(u)));
	}
	ALBEDO = col;
}
