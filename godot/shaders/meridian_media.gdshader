shader_type spatial;
render_mode unshaded;
uniform sampler2D city : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D industry : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D life : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D tech : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D posters : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D brands : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
instance uniform float phase;
void fragment(){
	// Each orientation has one continuous playlist. Wipes sample one tile per pixel.
	bool portrait = phase>=16.;
	float t = TIME/12.+phase-(portrait?16.:0.);
	float slot = floor(t)+step(UV.x,clamp(fract(t)*24.-23.,0.,1.));
	float id = mod(slot*(portrait?3.:5.),portrait?11.:16.);
	vec2 uv = (UV-.5)*(.965-.016*fract(t))+.5;
	vec2 dx=dFdx(UV), dy=dFdy(UV);
	vec3 picture;
	if(portrait){
		if(id<8.){
			vec2 grid=vec2(4.,2.);
			vec2 coord=(vec2(mod(id,4.),floor(id/4.))+uv)/grid;
			picture=textureGrad(brands,coord,dx/grid,dy/grid).rgb;
		}else{
			vec2 grid=vec2(3.,1.);
			picture=textureGrad(posters,(vec2(id-8.,0.)+uv)/grid,dx/grid,dy/grid).rgb;
		}
	}else{
		float tile=floor(id*.25);
		vec2 coord=(vec2(mod(tile,2.),floor(tile*.5))+uv)*.5;
		float channel=mod(id,4.);
		if(channel<1.) picture=textureGrad(city,coord,dx*.5,dy*.5).rgb;
		else if(channel<2.) picture=textureGrad(industry,coord,dx*.5,dy*.5).rgb;
		else if(channel<3.) picture=textureGrad(life,coord,dx*.5,dy*.5).rgb;
		else picture=textureGrad(tech,coord,dx*.5,dy*.5).rgb;
	}
	float sweep = exp(-abs(fract(t*3.)-UV.y)*41.);
	float led = .94+.06*cos(UV.y*470.);
	// Panel seams stay subtle on the big curved displays and fade at range.
	vec2 edge=abs(fract(UV*vec2(12.,8.))-.5);
	float joint=smoothstep(.483,.5,max(edge.x,edge.y))*(1.-smoothstep(.001,.006,length(dx)));
	ALBEDO = picture*led*(1.49+sweep*.24)*(1.-.36*joint);
}
