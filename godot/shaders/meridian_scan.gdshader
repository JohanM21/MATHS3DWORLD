shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;

instance uniform vec4 hue;
instance uniform float phase;

void fragment(){
	// The perimeter sweep and the cone share the same rotating aperture.
	vec2 p=UV*2.-1.;
	float time=TIME*2.7+phase;
	float iris=length(p);
	float pulse=.8+.2*sin(time*2.);
	float lamp=0.;
	if(UV2.x>.5){
		float beam=pow(1.-UV.y,1.8);
		lamp=beam*(.061+.041*pow(.5+.5*cos(UV.x*75.398-time),7.));
		lamp+=exp(-UV.y*33.)*.7;
	}else{
		vec2 axis=vec2(cos(time),sin(time));
		float sweep=smoothstep(.86,.99,dot(axis,p/max(.01,iris)));
		lamp=(.053+.26*sweep)*(1.-smoothstep(.0,.97,iris));
		lamp+=(.14+.51*sweep)*exp(-abs(iris-.77)*49.);
	}
	ALBEDO=hue.rgb;
	ALPHA=lamp*pulse*(1.-smoothstep(24.,46.,length(VERTEX)));
}
