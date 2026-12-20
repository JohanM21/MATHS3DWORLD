shader_type spatial;
render_mode unshaded;
uniform vec4 tint;
varying vec3 p;
varying vec3 axis;
varying float kind;
varying float power;
void vertex(){
	p=VERTEX;
	axis=NORMAL;
	kind=UV2.x;
	power=UV2.y;
}
float hash(vec2 coord){
	vec3 q=fract(coord.xyx*vec3(.1031,.103,.0973));
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
float band(float x,float w){
	return 1.-smoothstep(w,w+max(fwidth(x),.001),abs(x));
}
void fragment(){
	vec3 n=normalize(axis);
	vec3 r=reflect(-VIEW,NORMAL);
	vec2 uv=UV;
	vec3 albedo=COLOR.rgb;
	vec3 lamp=tint.rgb;
	vec2 panel=abs(n.y)>.75?p.xz:vec2(dot(p,vec3(n.z,0.,-n.x)),p.y);
	float rough=mix(hash(floor(panel*231.)),.5,smoothstep(.004,.012,length(fwidth(panel))));
	float edge=max(abs(uv.x-.5),abs(uv.y-.5));
	float gloss=.03;
	vec3 emit=vec3(0.);
	int m=int(kind+.5);
	if(m==1 || m==7){
		gloss=.25;
		albedo*=.92+.08*rough;
		albedo+=.085*smoothstep(.479,.497,edge);
		if(m==7){
			float slats=smoothstep(.51,.81,fract(panel.y*13.));
			albedo*=.34+.66*slats;
		}
	}
	if(m==2 || m==4 || m==10){
		if(m==10) albedo=vec3(.28,.296,.29);
		vec2 f=abs(fract(panel*(m==2?vec2(2.,4.):vec2(1.43)))-.5);
		gloss=.16;
		albedo*=.83+.1*rough-.43*smoothstep(.48,.495,max(f.x,f.y));
		if(m==4 || m==10){
			float pool=pow(.5+.5*cos(p.x*2.39),4.);
			emit+=lamp*(.028+.093*pool)*(.5+.5*rough);
			albedo*=.38+.62*pool;
		}
	}
	if(m==3){
		float grain=sin(panel.x*191.+3.*sin(panel.y*4.+sin(panel.x*10.)));
		albedo*=.81+.105*grain+.19*rough-.45*step(.91,fract(panel.x*6.));
		gloss=.077;
	}
	if(m==5 || m==12){
		emit=albedo*power;
		if(m==12){
			float ribs=1.-.55*band(fract(p.y*22.)-.5,.085);
			emit*=ribs*(.46+.76*max(0.,dot(NORMAL,VIEW)));
		}
		albedo*=.08;
	}
	if(m==6){
		// Animated waveform, channel bars, ticker and LED phosphor. All at
		// the sampling density of the visible screen, including close up.
		float t=TIME+floor(p.x*.9)*3.;
		float wave=.49+.124*sin(uv.x*13.-t*3.)+.043*cos(uv.x*51.+t*4.);
		vec2 grid=step(.93,fract(uv*vec2(13.,8.)));
		float trace=band(uv.y-wave,.018)*step(uv.x,.72);
		float bars=step(.762,uv.x)*step(.18,fract(uv.x*23.))*step(.35+.24*sin(t+floor(uv.x*23.)),uv.y);
		float text=step(uv.y,.17)*step(.34,fract(uv.x*29.))*step(.47,fract(uv.y*23.));
		emit=albedo*(.035+.05*(grid.x+grid.y)+trace*1.46+bars*.6+text*.43);
		emit+=vec3(.5,.71,.83)*band(uv.y-.86,.012);
		emit*=1.-smoothstep(.451,.495,edge);
		gloss=.14;
		albedo*=.038;
	}
	if(m==8){
		// Foil print, enamel shoulder, lid and a fine vertical barcode.
		float label=band(uv.y-.55,.233);
		float barcode=step(.66,uv.x)*step(.38,fract(uv.x*41.));
		float stripe=band(uv.y-.45+.07*sin(uv.x*7.),.061);
		albedo=mix(albedo,vec3(.93,.88,.74),label*max(barcode*.42,stripe));
		float logo=band(length((uv-vec2(.45,.43))*vec2(.77,1.))-.123,.019);
		float print_line=step(uv.x,.58)*step(.15,uv.x)*band(uv.y-.635,.045)*step(.43,fract(uv.x*16.));
		albedo+=.51*(band(uv.y-.73,.016)+band(uv.y-.32,.012)+logo+print_line);
		albedo*=1.-.5*smoothstep(.44,.5,edge);
		gloss=.29;
	}
	if(m==9){
		vec2 cell=uv*vec2(11.,25.);
		vec2 led=fract(cell);
		float id=hash(floor(cell)+floor(p.x)*31.);
		float flash=step(.63,fract(TIME*(.67+id)+id*98.));
		float spot=1.-smoothstep(.06,.172,length(led-vec2(.5,.67)));
		emit=mix(albedo,vec3(1.,.207,.021),step(.94,id))*spot*(.44+flash*1.1);
		albedo=vec3(.027,.037,.049)*(.18+.82*step(.13,led.y));
	}
	if(m==11){
		gloss=.24;
		float vein=sin(panel.x*7.+sin(panel.y*9.+panel.x*2.)*1.3);
		albedo+=.08*smoothstep(.88,.99,vein);
	}
	// Broad overhead bars and reflected light from the street-facing glass.
	float floor_ao=.48+.52*smoothstep(.11,.64,p.y);
	float wall_ao=.37+.63*smoothstep(.0,.48,4.72-abs(p.x));
	float falloff=.29+.58*max(n.y,0.)+.19*max(n.z,0.)+.13*abs(n.x);
	float ceiling=.46+.54*pow(.5+.5*cos((p.x+.12)*2.46),3.);
	float pool=1.-smoothstep(2.93,4.07,p.y);
	vec3 c=albedo*(vec3(.092,.116,.14)+lamp*falloff*ceiling*(.57+.56*pool))*wall_ao*floor_ao;
	float highlight=pow(.5+.5*cos(r.x*13.+r.y*8.+p.z*1.75),16.);
	float rim=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
	c+=gloss*(lamp*(.024+.42*highlight)+vec3(.14,.28,.42)*rim);
	float contact=m==10 ? mix(.13,1.,smoothstep(.21,.5,length(UV-.5))) : 1.;
	ALBEDO=(c+emit)*contact;
}
