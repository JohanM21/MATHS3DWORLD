shader_type spatial;
render_mode unshaded, fog_disabled;
varying vec3 tint;
varying vec3 normal_world;
varying vec2 extent;
void vertex(){
	tint = INSTANCE_CUSTOM.rgb;
	normal_world = normalize(MODEL_NORMAL_MATRIX*NORMAL);
	vec3 span = vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	extent = abs(NORMAL.y)>.5 ? span.xz : (abs(NORMAL.x)>.5 ? span.zy : span.xy);
}
void fragment(){
	vec2 edge = min(UV,1.-UV)*extent;
	float d = min(edge.x,edge.y);
	float rim = 1.-smoothstep(.012,.023+fwidth(d),d);
	float light = .53+.32*normal_world.y+.13*normal_world.x+.1*normal_world.z;
	float fresnel = pow(clamp(1.-abs(dot(NORMAL,VIEW)),0.,1.),3.);
	vec3 steel = tint*light+vec3(.08,.14,.23)*(rim+.75*fresnel);
	// Reflections of the overhead light banks on polished fittings.
	if((tint.r>.4 && tint.r<.55) || (tint.r>.7 && tint.r<.9)){
		vec3 ray = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
		float strip = exp(-24.*abs(ray.y-.52))+.45*exp(-40.*abs(ray.y+.27));
		steel = steel*(.57+.36*ray.y)+strip*(tint+vec3(.22,.23,.26));
	}
	ALBEDO = max(tint.r,max(tint.g,tint.b))>=1. ? tint : steel;
	// Highlight successive pulses along the exposed optical path.
	if(tint.b>4.){
		float pulse = fract(TIME*1.8);
		ALBEDO = tint*(.51+.49*pulse)+vec3(3.,1.4,4.)*exp(-abs(UV.y-pulse)*12.);
	}
}
