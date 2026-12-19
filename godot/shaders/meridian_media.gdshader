shader_type spatial;
render_mode unshaded;
uniform sampler2D campaigns : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
instance uniform float phase;
uniform bool portrait;
void fragment(){
	// Staggered matte wipes keep neighbouring screens from flashing in sync.
	float t = TIME*(portrait?.046:.074)+phase;
	float id = mod(floor(t)+step(UV.x,clamp(fract(t)*22.-21.,0.,1.)),portrait?3.:4.);
	vec2 uv = clamp((UV-.5)*(1.-.023*fract(t))+.5,.006,.994);
	vec2 coord=portrait ? (vec2(id,0.)+uv)/vec2(3.,1.) : (vec2(mod(id,2.),floor(id*.5))+uv)*.5;
	vec2 scale=portrait?vec2(1./3.,1.):vec2(.5);
	vec3 picture=textureGrad(campaigns,coord,dFdx(UV)*scale,dFdy(UV)*scale).rgb;
	float sweep = exp(-abs(fract(t*3.)-UV.y)*41.);
	float led = .94+.06*cos(UV.y*470.);
	ALBEDO = picture*led*(1.24+sweep*.24);
}
