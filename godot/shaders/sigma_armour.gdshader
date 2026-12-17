shader_type spatial;
render_mode unshaded, fog_disabled;
varying vec3 pos;
varying vec3 n;
void vertex(){
	pos = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	n = normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
	vec2 p = vec2(pos.x+pos.z,pos.y);
	if(abs(n.y)>.8) p = pos.xz;
	vec2 tile = fract(p/vec2(3.,4.));
	vec2 edge = min(tile,1.-tile);
	float d = min(edge.x,edge.y);
	float aa = max(fwidth(d),.002);
	float fade = 1.-smoothstep(.06,.27,abs(fwidth(p.y))*.25);
	float joint = 1.-smoothstep(.007,.007+aa,d);
	float bevel = 1.-smoothstep(.003,.003+aa,abs(d-.022));
	vec3 col = vec3(.047,.064,.148)*(.78+.27*n.y+.18*n.x);
	col *= .6+.4*smoothstep(0.,.36,edge.x);
	col += fade*(.036*bevel-.58*joint*col);
	float slot = step(.72,tile.x)*step(tile.x,.92)*step(.81,tile.y)*step(tile.y,.86);
	col += slot*fade*vec3(.2,.82,1.3)*(.5+.5*sin(TIME*3.+floor(p.x/3.)+floor(p.y/4.)));
	ALBEDO = col;
}
