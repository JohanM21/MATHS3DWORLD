shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D ads : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D tech : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D life : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform int playlist[12];
uniform float length_m = 200.0;

void fragment(){
	// UVs are metres along the arch and down the corridor. Reverse the
	// right bank so both walls read left to right from the centre aisle.
	bool overhead = abs(UV.x) < 10.;
	float bay = UV.y * (overhead ? 15. : 7.) / length_m;
	vec2 panel = overhead ? vec2(.5 + UV.x / 20., fract(bay))
		: vec2(UV.x > 0. ? 1.-fract(bay) : fract(bay), (abs(UV.x)-10.)/18.27433);
	vec2 size_m = overhead ? vec2(20., length_m/15.) : vec2(length_m/7.,18.27433);
	vec2 edge = min(panel,1.-panel)*size_m;
	float rim = min(edge.x,edge.y);
	float aa = clamp(max(fwidth(UV.x),fwidth(UV.y)),.01,.35);
	float id = floor(bay) + (overhead ? 2. : (UV.x > 0. ? 1.37 : 0.));
	// Stagger the playlists and sweep a bright scan head across each change.
	// Each wall bay spans roughly two ceiling bays. Leave space between
	// their playlist positions even when one screen advances early.
	float start = overhead ? floor(bay) : 2.*floor(bay)+(UV.x>0. ? 9. : 5.);
	float clock = TIME/9. + (overhead ? .06*floor(bay) : fract(id*.31));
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
	vec3 neon = mix(vec3(.05,.82,1.),vec3(1.,.08,.56),.5+.5*cos(id*3.));
	float scan = 1.-smoothstep(.0,.012+aa/size_m.x,abs(delta));
	float lines = cos(panel.y*size_m.y*42.)*(1.-smoothstep(.025,.075,aa));
	picture = picture*(1.18+.075*lines)+neon*scan*2.;
	// Recessed bezel, segmented running lights and playback indicator.
	vec3 frame = vec3(.012,.019,.048)+neon*.095*exp(-abs(rim-.4)*5.);
	float rail = 1.-smoothstep(.035,.035+aa,abs(rim-.34));
	float lit = edge.y < edge.x && panel.y>.5 ? step(panel.x,phase)
		: step(.12,fract((edge.x+edge.y)*.65));
	frame += neon*rail*(.18+1.65*lit);
	ALBEDO = mix(frame,picture,smoothstep(.6,.6+aa,rim));
}
