shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
uniform sampler2D ads : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D tech : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D life : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform int playlist[12];
uniform float length_m = 200.0;

void fragment(){
	// UVs are metres along the arch and down the corridor. Reverse the
	// right bank so both walls read left to right from the centre aisle.
	bool overhead = abs(UV.x) < 10.;
	float bay = UV.y * 7. / length_m;
	vec2 panel = vec2(UV.x > 0. ? 1.-fract(bay) : fract(bay), (abs(UV.x)-10.)/18.27433);
	vec2 size_m = vec2(length_m/7.,18.27433);
	vec2 edge = min(panel,1.-panel)*size_m;
	float rim = min(edge.x,edge.y);
	float aa = clamp(max(fwidth(UV.x),fwidth(UV.y)),.01,.35);
	float id = floor(bay) + (UV.x > 0. ? 1.37 : 0.);
	float start = 2.*floor(bay)+(UV.x>0. ? 9. : 5.);
	float clock = TIME/9. + fract(id*.31);
	float phase = fract(clock);
	float sweep = (phase-.88)*10.-.1;
	float delta = sweep-panel.x;
	int campaign = playlist[int(mod(floor(clock)+start+step(0.,delta),12.))];
	float slot = float(campaign % 4);
	vec2 tile = vec2(mod(slot,2.),floor(slot*.5));
	vec2 uv = (panel-.5)*size_m/(size_m-1.2);
	uv = clamp(.5+uv*(.985-.018*sin(phase*3.14159)),.006,.994);
	// Explicit gradients keep mip selection stable across the moving wipe.
	vec2 dx = dFdx(uv)*.5;
	vec2 dy = dFdy(uv)*.5;
	vec2 coord = (tile+uv)*.5;
	vec3 picture;
	if (campaign < 4) {
		picture = textureGrad(ads,coord,dx,dy).rgb;
	} else if (campaign < 8) {
		picture = textureGrad(tech,coord,dx,dy).rgb;
	} else {
		picture = textureGrad(life,coord,dx,dy).rgb;
	}
	vec3 neon = UV.x > 0. ? vec3(.05,.82,1.) : vec3(1.,.08,.56);
	float scan = 1.-smoothstep(.0,.012+aa/size_m.x,abs(delta));
	float lines = cos(panel.y*size_m.y*42.)*(1.-smoothstep(.025,.075,aa));
	picture = picture*(.52+.04*lines)+neon*scan*.75;
	// Dark ribs catch just the spill from the nearest screen.
	vec3 frame = vec3(.002,.003,.008)+neon*.023*exp(-abs(rim-.65)*4.);
	ALBEDO = mix(frame,picture,smoothstep(.72,.72+aa,rim));
	if (overhead) {
		float seam = abs(fract(UV.y*.35)-.5);
		ALBEDO = vec3(.001,.002,.005)+neon*.035*pow(abs(UV.x)*.1,5.)*smoothstep(.01,.06,seam);
	}
}
