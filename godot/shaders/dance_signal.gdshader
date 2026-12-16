shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D skin : source_color, filter_linear_mipmap, hint_default_white;
uniform vec4 dye : source_color = vec4(1.);
varying float height;
void vertex(){
	height = (MODEL_MATRIX * vec4(VERTEX,1.)).y;
}
void fragment(){
	vec4 tex = texture(skin,UV)*dye;
	// Narrow gaps let the background through without sorting hair against skin.
	float y = height*12.0 - TIME*0.85;
	if(tex.a < 0.4 || (fract(y)<0.085 && fwidth(y)<0.48)) discard;
	float rim = pow(1.-abs(dot(normalize(NORMAL),VIEW)),3.);
	float sweep = pow(1.-abs(fract(height*0.21-TIME*0.38)*2.-1.),18.);
	vec3 neon = mix(vec3(0.58,0.12,1.),vec3(0.04,0.9,1.),0.5+0.5*sin(height*1.6+TIME));
	float shade = 0.66+0.22*dot(normalize(NORMAL),normalize(vec3(-0.4,0.7,0.6)));
	ALBEDO = tex.rgb*vec3(0.84,1.0,1.16)*shade*(0.94+0.10*sin(y*6.283)) + neon*(0.045+rim*1.25+sweep*0.24);
}
