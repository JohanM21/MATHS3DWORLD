shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never;
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform float offset;
void fragment(){
	// The top quarter is the projector's fan of light.
	vec2 uv = vec2(FRONT_FACING ? UV.x : 1.-UV.x,(UV.y-.25)/.75);
	float t = TIME*.1+offset;
	float id = mod(floor(t),4.);
	vec3 neon = mix(vec3(.05,2.,4.),vec3(3.,.08,1.3),mod(offset,2.));
	vec2 tile = vec2(mod(id,2.),floor(id*.5));
	vec3 ad = texture(atlas,(tile+clamp(uv,.004,.996))*.5).rgb;
	vec2 edge = min(uv,1.-uv);
	float scan = exp(-65.*abs(uv.y-fract(t*3.)));
	float bars = .88+.12*sin(uv.y*275.-TIME*4.);
	float frame = 1.-smoothstep(.006,.013,min(edge.x,edge.y));
	ALBEDO = ad*1.7*bars+neon*(.025+scan*.24+frame*.8);
	ALPHA = .84+.12*frame;
	if(uv.y<0.){
		float ray = abs(uv.x-.5)/max(.02,UV.y*2.);
		ALBEDO = neon;
		ALPHA = (1.-smoothstep(.94,1.,ray))*(.08+.07*pow(abs(cos(ray*18.+TIME)),8.)+.22*exp(-UV.y*18.));
	}
}
