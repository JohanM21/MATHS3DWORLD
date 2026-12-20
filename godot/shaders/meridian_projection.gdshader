shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform sampler2D displays : source_color, filter_linear_mipmap, repeat_disable;
instance uniform float channel;
void fragment(){
	vec2 uv=UV;
	if(!FRONT_FACING) uv.x=1.-uv.x;
	float t=TIME*.31+channel;
	float line=exp(-abs(fract(t)-uv.y)*44.);
	vec2 coord=(vec2(mod(channel,2.),floor(channel*.5))+clamp(uv,.004,.996))*.5;
	vec3 picture=texture(displays,coord).rgb;
	vec2 edge=min(uv,1.-uv);
	float scan=.84+.16*cos(uv.y*391.+TIME*5.);
	float brackets=step(min(edge.x,edge.y),.009)*step(max(edge.x,edge.y),.12);
	float border=1.-smoothstep(.0,.016,min(edge.x,edge.y));
	vec3 tint=mix(vec3(.16,.71,1.),vec3(1.,.26,.084),step(1.5,channel));
	ALBEDO=picture*(.61+tint)*1.3+tint*(brackets+.23*border+.025+line*.11);
	ALPHA=scan*(.69+.23*line)*smoothstep(1.,8.,length(VERTEX))*(1.-smoothstep(85.,139.,length(VERTEX)));
}
