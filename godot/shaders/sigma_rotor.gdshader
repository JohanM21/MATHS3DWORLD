shader_type spatial;
render_mode unshaded, fog_disabled;
uniform vec3 signal_color;
uniform float speed;
varying vec3 local;
void vertex(){
	local = VERTEX;
}
void fragment(){
	// Continuous encoder scale around the axle. Both faces carry the same signal.
	float u = atan(local.x,local.z)/6.2831853+.5;
	float sector = fract(u*12.);
	float y = abs(local.y);
	float light = .5+.5*dot(NORMAL,normalize(vec3(-.6,.7,.35)));
	float edge = pow(clamp(1.-abs(dot(NORMAL,VIEW)),0.,1.),2.);
	vec3 col = vec3(.12,.19,.3)*(.32+light)+edge*vec3(.18,.28,.4);
	float packet = pow(fract(u*4.-TIME*speed),6.);
	float tick = smoothstep(.14,.28,abs(fract(u*144.)-.5));
	float gap = smoothstep(.025,.055,min(sector,1.-sector));
	float lane = 1.-smoothstep(.06,.095,y);
	float trim = smoothstep(.235,.26,y);
	col *= .42+.58*gap;
	col += signal_color*gap*(lane*(.6+packet*2.)+trim*(.23+tick*.8+packet));
	ALBEDO = col;
}
