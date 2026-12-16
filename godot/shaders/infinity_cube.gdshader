shader_type spatial;
render_mode unshaded;
varying vec3 surface;
varying vec3 sight;
uniform float side_length;

void vertex() {
	surface = VERTEX / side_length;
	sight = VERTEX - (inverse(MODELVIEW_MATRIX)*vec4(0.,0.,0.,1.)).xyz;
}

// At each reflected face the second closest plane gives the distance to an LED.
float middle(vec3 v) {
	return max(min(v.x,v.y),min(max(v.x,v.y),v.z));
}

void fragment() {
	vec3 ray = normalize(sight);
	vec3 origin = surface+0.5;
	vec3 stride = 1.0/max(abs(ray),vec3(0.00001));
	vec3 next = mix(origin,1.0-origin,step(vec3(0.),ray))*stride;
	vec3 aqua = vec3(0.005,0.94,0.68);
	vec3 col = vec3(0.001,0.008,0.014);
	float weight = 1.0;
	float aa = max(length(fwidth(surface))*0.36,0.001);
	// Unfold opposing mirrors into repeated unit cells along the view ray.
	// Each crossing is another reflection, with no extra cameras or textures.
	for (int i=0; i<16; i++) {
		float t = min(next.x,min(next.y,next.z));
		vec3 hit = origin + t*ray;
		vec3 dist = abs(fract(hit+0.5)-0.5);
		float edge = middle(dist);
		float width = min(0.06,aa*(1.0+t*0.55));
		float wire = (1.0-smoothstep(0.006,0.009+width,edge))/(1.0+width*48.0);
		float glow = exp(-edge*42.0);
		float phase = dot(hit,vec3(2.4,1.7,3.8))+TIME*0.38;
		vec3 prism = 0.5+0.5*cos(phase+vec3(0.,2.1,4.2));
		vec3 tint = mix(aqua,prism,0.82*weight);
		col += weight*tint*(wire*1.65+0.22*glow);
		weight *= 0.824;
		next += step(next,vec3(t+0.00001))*stride;
	}
	float rim = middle(0.5-abs(surface));
	float glint = pow(1.0-abs(dot(VIEW,NORMAL)),3.0);
	col += vec3(0.025,0.22,0.24)*glint;
	col *= smoothstep(0.007,0.019,rim);
	col += (aqua+vec3(0.55))*exp(-abs(rim-0.014)*280.0);
	col += vec3(0.05,0.36,0.35)*exp(-rim*58.0);
	ALBEDO = col;
}
