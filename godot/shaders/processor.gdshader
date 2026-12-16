shader_type spatial;
render_mode unshaded;
instance uniform vec4 tint : source_color = vec4(0.1,0.8,1.0,1.0);
instance uniform float phase = 0.0;

void fragment(){
	vec2 p = abs(UV - 0.5) * 2.0;
	// Fold four banks of pins into one, with 45-degree fan-out bends.
	float x = max(p.x,p.y);
	float y = min(p.x,p.y);
	float bend = clamp(x - 0.36,0.0,0.42);
	float lane = (y - bend * 0.32) * 42.0;
	float id = floor(lane);
	float seed = fract(sin(id*73.1 + phase)*431.7);
	float d = abs(fract(lane)-0.5);
	float end_x = 0.82 + seed*0.15;
	float aa = clamp(fwidth(lane)*0.5,0.015,0.45);
	vec3 col = vec3(0.006,0.016,0.029) + vec3(0.009)*step(0.95,fract(x*24.0));
	if(id >= 0.0 && id < 11.0){
		float trace = 1.0-smoothstep(0.09,0.14+aa,d);
		float via = length(vec2((x-end_x)*42.0,d));
		float pulse = fract(x*0.86 - TIME*(0.34+seed*0.29) + seed + phase);
		float beam = pow(pulse,9.0) * smoothstep(0.0,0.06,1.0-pulse);
		vec3 light = mix(tint.rgb,vec3(0.14,0.94,1.0),step(0.65,seed));
		if(x < end_x){
			col += trace*vec3(0.095,0.053,0.024);
			col += light*(0.09*trace+beam*(trace*6.0+1.4*exp(-d*3.0)));
		}
		if(via < 0.39) col = via < 0.19 ? light*beam*3.0 : vec3(0.55,0.34,0.15);
		if(x < 0.338 && d < 0.31) col = vec3(0.76,0.53,0.25)*(1.0-d*2.0);
	} else {
		// Rows of ceramic passives with silver contacts.
		vec2 part = abs(fract(p*vec2(12.,24.))-0.5);
		float contact = 1.0-smoothstep(0.28,0.42,max(part.x,part.y));
		col += vec3(0.014+0.052*smoothstep(0.17,0.25,part.x))*contact;
	}
	if(x < 0.279){
		vec2 die = fract(p*vec2(11.,17.));
		float blocks = step(0.08,min(die.x,die.y));
		col = vec3(0.027,0.048,0.089) + blocks*tint.rgb*(0.12+0.26*fract(p.y*160.));
		col += vec3(0.32,0.47,0.66)*pow(max(0.,1.-abs(UV.x+UV.y-0.98)*6.),3.);
		if(x>0.253) col = vec3(0.37,0.42,0.5);
		if(abs(x-0.235)<0.006) col = tint.rgb*2.0;
	}
	ALBEDO = col;
}
