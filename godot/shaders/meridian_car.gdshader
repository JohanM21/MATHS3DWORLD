shader_type spatial;
render_mode unshaded, cull_disabled;
instance uniform vec4 enamel : source_color;
varying vec3 pos;
void vertex(){pos=VERTEX;}
void fragment(){
	vec3 n=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
	vec3 r=reflect(-normalize(CAMERA_POSITION_WORLD-(MODEL_MATRIX*vec4(pos,1.)).xyz),n);
	float rim=pow(1.-abs(dot(NORMAL,VIEW)),3.);
	// Broken bands of lit office windows reflected across the bodywork.
	vec3 neon=mix(vec3(.015,.39,.61),vec3(.88,.09,.019),smoothstep(-.4,.4,r.x));
	float lines=pow(.5+.5*cos(r.x*19.+r.y*8.+pos.x*1.6),9.);
	float strip=1.-smoothstep(.008,.053,abs(r.y-.49+.112*pos.x));
	vec3 reflections=neon*(.048+.34*lines+.21*rim)+vec3(.74,.82,.95)*strip;
	vec3 paint=COLOR.r>.7?enamel.rgb:COLOR.rgb*.49;
	float spec=COLOR.r<.05 && COLOR.b<.07?.048:1.;
	vec3 c=paint*(.12+.55*abs(n.y))+reflections*spec;
	c*=smoothstep(.01,.5,pos.y)*.86+.14;
	ALBEDO=COLOR.a<.5?COLOR.rgb*3.:c;
}
