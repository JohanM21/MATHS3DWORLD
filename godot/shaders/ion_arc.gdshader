shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;
uniform vec3 charge;
uniform float seed;

float hash(float n){
	return fract(sin(n*43.71+seed)*4375.21)-.5;
}
float crack(float x,float phase){
	float i = floor(x);
	return mix(hash(i+phase),hash(i+1.+phase),fract(x));
}
void fragment(){
	float x = UV.x;
	float tick = floor(TIME*13.+seed)*83.;
	float taper = 4.*x*(1.-x);
	float y = (UV.y-.5)*5.;
	float path = taper*(1.3*crack(x*10.,tick)+.57*crack(x*31.,tick)+.24*crack(x*73.,tick));
	float d = abs(y-path);
	float split = abs(y-path-taper*(.8*sin(x*14.+seed)+.5*crack(x*24.,tick+9.)));
	float pulse = pow(fract(x-TIME*1.6+seed),6.);
	float halo = .22/(.14+d*3.)+.08/(.13+split*4.);
	float core = 1.-smoothstep(.012,.065,d);
	float fork = 1.-smoothstep(.0,.045,split);
	float endcap = length(vec2(min(x,1.-x)*15.,y));
	ALBEDO = charge*(halo+core+fork*.65+1.6*exp(-endcap*3.))*(.75+pulse)+vec3(core*.85);
	ALPHA = 1.-smoothstep(1.7,2.45,abs(y));
}
