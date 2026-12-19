shader_type spatial;
render_mode unshaded, cull_disabled;
instance uniform vec4 enamel : source_color;
varying vec3 pos;
void vertex(){pos=VERTEX;}
void fragment(){
	vec3 n=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
	vec3 r=reflect(-normalize(CAMERA_POSITION_WORLD-(MODEL_MATRIX*vec4(pos,1.)).xyz),n);
	float rim=pow(1.-min(1.,abs(dot(NORMAL,VIEW))),3.);
	// Broken bands of lit office windows reflected across the bodywork.
	vec3 neon=mix(vec3(.015,.39,.61),vec3(.88,.09,.019),smoothstep(-.4,.4,r.x));
	float lines=pow(.5+.5*cos(r.x*19.+r.y*8.+pos.x*1.6),9.);
	float strip=1.-smoothstep(.008,.053,abs(r.y-.49+.112*pos.x));
	float skyline=.5+.5*cos(r.y*76.+r.x*12.+pos.x*3.);
	float sheen=smoothstep(.15,.83,skyline)*smoothstep(.16,.88,r.y);
	vec3 reflections=neon*(.019+.17*lines+.21*rim)+vec3(.36,.43,.58)*strip;
	reflections+=vec3(.048,.065,.09)*sheen;
	vec3 paint=COLOR.r>.7?enamel.rgb:COLOR.rgb*.49;
	float spec=COLOR.r<.05 && COLOR.b<.07?.048:.39+.61*rim;
	vec3 c=paint*(.085+.43*abs(n.y))+reflections*spec;
	// Give glass a deep tint and cut the door shut lines into painted panels.
	if(COLOR.r<.055 && COLOR.b>.1) c=c*.52+vec3(.025,.056,.082)*rim;
	if(COLOR.r>.7 && abs(pos.z)>.94){
		float seam=min(abs(pos.x+.99-.18*pos.y),abs(pos.x-.32+.12*pos.y));
		c*=.18+.82*smoothstep(.005,.014+fwidth(pos.x),seam);
	}
	c*=smoothstep(.01,.5,pos.y)*.72+.28;
	ALBEDO=COLOR.a<.5?COLOR.rgb*3.:c;
}
