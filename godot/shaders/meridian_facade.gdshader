shader_type spatial;
render_mode unshaded;
uniform sampler2D windows : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
varying vec3 world;
varying vec3 axis;
varying vec4 finish;
void vertex(){
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	axis = normalize(mat3(MODEL_MATRIX)*NORMAL);
	finish = INSTANCE_CUSTOM;
}
float hash(vec2 p){
	vec3 q=fract(p.xyx*vec3(.1031,.103,.0973));
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
void fragment(){
	vec3 ink = finish.rgb;
	vec3 eye = normalize(CAMERA_POSITION_WORLD-world);
	vec3 r = reflect(-eye,axis);
	float x = dot(world,vec3(axis.z,0.,-axis.x));
	float y = world.y;
	float side = floor(dot(world,axis)*2.);
	float strip = pow(.5+.5*cos(r.x*19.+r.z*23.),10.);
	float sky = smoothstep(-.2,.7,r.y);
	float glow = exp(-abs(y-8.)*.047);
	vec3 bounce = mix(vec3(.015,.03,.08),ink*.12,.72)*glow;
	vec3 glass = vec3(.008,.015,.022)*(.31+sky+strip)+bounce*(.19+strip*.53);
	vec3 c = glass;
	if(finish.a>3.5){
		// Inset the window behind its physical mullions and soften the
		// view through the glass at grazing angles.
		float id=finish.a-4.;
		vec2 tile=vec2(mod(id,2.),floor(id*.5));
		float facing=max(.0,dot(axis,eye));
		vec2 ray=vec2(dot(eye,vec3(axis.z,0.,-axis.x)),-eye.y);
		vec2 uv=UV-(UV*(1.-UV))*ray*vec2(.19,.32);
		vec3 shop=texture(windows,(tile+clamp(uv,.004,.996))/vec2(2.,3.)).rgb;
		c=shop*(.56+.73*facing)+glass*(1.3-facing);
	}else if(finish.a>2.5){
		c=ink;
	}else if(finish.a<.5 || abs(axis.y)>.7){
		// Dark alloy rain screens with inset fasteners and brushed edges.
		vec2 f=abs(fract(vec2(x*.49,y))-.5);
		float joint = smoothstep(.47,.499,max(f.x,f.y));
		c = ink*(.32+.36*axis.y+.17*axis.x+.28*sky)+glass*.42;
		float grime=hash(floor(vec2(x*.49,y)));
		float runoff=hash(floor(vec2(x*19.,y*.24)));
		c*=.59+.24*grime+.12*runoff;
		c*=1.-joint*.7*step(abs(axis.y),.4);
		c+=vec3(.11,.072,.034)*step(.487,f.x)*grime*step(.77,runoff);
		c*=.51+.49*smoothstep(0.,2.8,y);
	}else{
		// Different glazing modules for narrow bays and panoramic offices.
		float module_width=mix(1.23,2.38,hash(vec2(side,1.)));
		vec2 uv=vec2(x,y-20.)/vec2(module_width,3.44);
		vec2 f=fract(uv);
		vec2 aa=clamp(fwidth(uv)*.5,vec2(.007),vec2(.22));
		vec2 aperture=smoothstep(vec2(.032,.11)-aa,vec2(.032,.11)+aa,min(f,1.-f));
		float pane=aperture.x*aperture.y;
		vec2 room=floor(uv/vec2(3.,1.))+side;
		float seed=hash(room);
		float blind=hash(floor(uv)+side);
		float occupancy=hash(vec2(side,floor(uv.y)));
		float lit=smoothstep(.64,.81,seed+.34*(occupancy-.28));
		vec3 lamp=mix(vec3(.51,.76,1.),vec3(1.,.51,.21),step(.59,hash(room+8.)));
		lamp=mix(lamp,ink,.12);
		// Recessed partitions and luminous ceiling slats shift behind the mullions.
		float depth=1./max(.22,dot(axis,eye));
		vec2 back=uv-vec2(dot(eye,vec3(axis.z,0.,-axis.x)),eye.y)*depth*.49;
		float separator=smoothstep(.04,.09,fract(back.x*.5));
		float slat=smoothstep(.39,.45,fract(back.x*2.))*step(.74,f.y);
		float shade=1.-.85*smoothstep(.34+.6*blind,.47+.6*blind,f.y);
		float light=(.09+.24*blind+slat*.94)*shade;
		// Furniture silhouettes and louvres fade out before they become subpixel.
		float detail=1.-smoothstep(.032,.15,aa.x);
		float desk=step(.16,fract(back.x*.82))*step(f.y,.27+.16*blind);
		float louvre=step(.68,blind)*smoothstep(.18,.48,fract(f.y*13.));
		light*=1.-detail*max(.68*desk,.38*louvre);
		// Broken reflections of neighbouring towers roll across the curtain wall.
		float azimuth=dot(r,vec3(axis.z,0.,-axis.x));
		float tower=hash(vec2(floor(azimuth*8.),side));
		float outline=smoothstep(.04,.12,r.y-.62*tower);
		vec3 haze=mix(vec3(.015,.052,.095),vec3(.11,.043,.125),tower);
		glass+=haze*(.23+outline)*(.27+.73*pow(1.-clamp(dot(axis,eye),0.,1.),2.));
		c=glass*(.17+.76*pane)+pane*lit*lamp*light*(.21+.79*separator);
		c+=ink*.012*glow;
		// Shadow under each projecting floor edge and light caught by its sill.
		c*=1.-.52*smoothstep(.76,1.,f.y)*detail;
		c+=vec3(.056,.067,.077)*detail*(1.-smoothstep(.008,.025,abs(f.y-.094)));
	}
	ALBEDO=c;
}
