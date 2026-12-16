shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never;
uniform sampler2D portraits : source_color, filter_linear_mipmap, repeat_disable;
instance uniform float phase = 0.0;
void fragment(){
	float t = TIME + phase;
	vec2 uv = UV;
	uv.y += 0.009*sin(t*1.6);
	float scan = fract(t*0.22);
	float sweep = exp(-abs(scan-uv.y)*48.);
	uv.x += sweep*0.005*sin(uv.y*310.);
	uv.x = (clamp(uv.x,0.006,0.994)+mod(phase,2.0))*0.5;
	vec3 face = texture( portraits, uv ).rgb;
	vec3 rim = mix(vec3(1.,0.14,0.56),vec3(0.05,0.87,1.),mod(phase,2.));
	float mask = smoothstep(0.,0.12,min(UV.y,1.-UV.y))*smoothstep(0.,0.07,min(UV.x,1.-UV.x));
	float lines = 0.87+0.13*sin(UV.y*540.-t*4.);
	ALBEDO = (face*1.6+rim*(0.042+0.44*length(face)))*(lines+sweep)*mask;
	ALPHA = 0.86;
}
