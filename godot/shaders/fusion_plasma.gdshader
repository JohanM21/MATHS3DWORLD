shader_type spatial;
render_mode unshaded, fog_disabled;
uniform float pulse_age = 10.;
varying vec3 sphere;
void vertex(){
	sphere = normalize(VERTEX);
}
void fragment(){
	// Twisted latitude bands drift through each other beneath a hot corona.
	vec3 p = normalize(sphere);
	float a = atan(p.z,p.x);
	float t = TIME*.8;
	float v = p.y+.13*sin(3.*a+t+4.*p.y)+.07*sin(5.*a-2.*t-6.*p.y);
	float flux = sin(17.*v+2.*sin(4.*a+t)+t);
	float filaments = .025/(.025+abs(flux));
	float rim = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),2.);
	vec3 col = mix(vec3(.023,.001,.12),vec3(.002,.19,.85),.5+.5*flux);
	col += vec3(2.,.13,1.2)*filaments+vec3(.3,2.,3.)*rim;
	col += vec3(1.6,.65,.16)*.035/(.014+abs(v));
	ALBEDO = col+vec3(.6,1.6,1.8)*exp(-pulse_age*2.);
}
