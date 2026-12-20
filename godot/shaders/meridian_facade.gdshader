shader_type spatial;
render_mode unshaded;
varying vec3 world;
varying vec3 axis;
varying vec4 finish;
varying vec3 local;
void vertex(){
	local=VERTEX;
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
	vec3 bounce = mix(vec3(.015,.03,.08),ink*.067,.58)*glow;
	vec3 glass = vec3(.006,.011,.016)*(.31+sky+strip)+bounce*(.17+strip*.47);
	float west=(1.-smoothstep(-96.,-75.,world.x))*smoothstep(-96.,-74.,world.z);
	float east=smoothstep(74.,94.,world.x)*smoothstep(-96.,-74.,world.z);
	float pier=1.-smoothstep(-96.,-75.,world.z);
	vec3 c = glass;
	if(finish.a>3.5){
		// Ducted impeller behind a stationary wire grille. Local coordinates
		// keep every fan centred even on a rotated plant room.
		vec2 q=local.xy*2.;
		float radius=length(q);
		float spin=TIME*(1.9+1.6*fract(ink.g*37.));
		float blade=sin(9.*(atan(q.y,q.x+.00001)+radius*.69+spin));
		float grill=abs(sin(radius*58.));
		float ribs=abs(sin(6.*atan(q.y,q.x+.00001)));
		float metal=max(1.-smoothstep(.07,.22,grill),1.-smoothstep(.02,.086,ribs));
		float rim=1.-smoothstep(.025,.055,abs(radius-.91));
		c=vec3(.008,.012,.017)+ink*(.19+.44*q.y)*smoothstep(-.2,.1,blade);
		c+=vec3(.04,.053,.066)*metal;
		c=mix(c,ink*.33,step(.91,radius)+step(radius,.19));
		c+=vec3(.13,.14,.15)*rim*(.7+q.y*.5)+ink*.74*step(radius,.08);
	}else if(finish.a>2.5){
		c=ink;
	}else if(finish.a<.5 || abs(axis.y)>.7){
		// Dark alloy rain screens with inset fasteners and brushed edges.
		vec2 panel=vec2(x*.49,y);
		if(abs(axis.y)>.7) panel=world.xz*.52;
		vec2 f=abs(fract(panel)-.5);
		float joint = smoothstep(.47,.499,max(f.x,f.y));
		c = ink*max(.053,.21+.23*axis.y+.095*axis.x+.16*sky)+glass*.37;
		float grime=hash(floor(panel));
		float runoff=hash(floor(vec2(x*19.,y*.24)));
		c*=.59+.24*grime+.12*runoff;
		c*=1.-joint*.7*step(abs(axis.y),.4);
		c+=vec3(.11,.072,.034)*step(.487,f.x)*grime*step(.77,runoff);
		c*=.51+.49*smoothstep(0.,2.8,y);
		// Narrow specular bands on folded edges and coloured spill from street signs.
		float lip=1.-smoothstep(.0,.019,abs(max(f.x,f.y)-.468));
		float pool=.5+.5*cos(x*.628+side*.37);
		vec3 shop_light=mix(vec3(.31,.072,.022),vec3(.014,.144,.22),pool);
		c+=shop_light*exp(-abs(y-4.9)*.58)*(.15+.28*strip)*(.41+.59*grime);
		c+=vec3(.07,.08,.094)*lip*strip*grime;
		c+=shop_light*.22*exp(-abs(y-13.6)*.68)*strip;
		// Bronze and stainless trim pick up grazing highlights. Painted dock
		// steel gets recessed rivets and vertical rain stains instead.
		float grazing=1.-clamp(dot(axis,eye),0.,1.);
		float edge_lit=pow(grazing,3.)+strip;
		c+=ink*(.16+.24*west)*edge_lit*(.23+grime*.72);
		c+=vec3(.39,.038,.057)*east*exp(-abs(y-5.)*.46)*(.22+.58*strip);
		c+=vec3(.17,.13,.057)*west*exp(-abs(y-4.)*.52)*(.16+.27*strip);
		float rivet=length((f-vec2(.456,.421))*vec2(2.,1.));
		float stain=hash(floor(vec2(x*31.,y*.114)));
		c*=1.-pier*(.76*(1.-smoothstep(.013,.029,rivet))+.31*pow(stain,6.));
		c+=pier*vec3(.12,.079,.041)*exp(-abs(rivet-.03)*292.);
		// Rolled hems and rows of small retaining screws on the larger panels.
		// Keep the smallest scratches and rain tracks out of distant views.
		float near=1.-smoothstep(.012,.065,length(fwidth(panel)));
		float grain=hash(floor(panel*vec2(281.,467.)));
		float wear=hash(floor(panel*vec2(76.,1.5)));
		float seam=max(f.x,f.y);
		float rim=max(abs(local.x),abs(local.y));
		if(abs(local.x)>.499) rim=max(abs(local.y),abs(local.z));
		if(abs(local.y)>.499) rim=max(abs(local.x),abs(local.z));
		c*=1.-near*(.15*grain+.3*pow(wear,8.)+.79*(1.-smoothstep(.016,.03,rivet)));
		c+=near*vec3(.19,.21,.23)*(.26+strip)*(exp(-abs(rivet-.033)*317.)+.29*smoothstep(.486,.499,rim));
		c+=near*vec3(.065,.092,.13)*pow(wear,8.)*smoothstep(.3,.48,seam)*strip;
	}else{
		// Different glazing modules for narrow bays and panoramic offices.
		float module_width=mix(.96,1.88,hash(vec2(side,1.)));
		vec2 uv=vec2(x,y-20.)/vec2(module_width*(1.+.54*west+.48*east),3.44+1.22*east);
		vec2 f=fract(uv);
		vec2 aa=clamp(fwidth(uv)*.5,vec2(.007),vec2(.22));
		vec2 aperture=smoothstep(vec2(.032,.11)-aa,vec2(.032,.11)+aa,min(f,1.-f));
		float pane=aperture.x*aperture.y;
		vec2 room=floor(uv/vec2(3.,1.))+side;
		float seed=hash(room);
		float blind=hash(floor(uv)+side);
		float occupancy=hash(vec2(side,floor(uv.y)));
		float lit=smoothstep(.55,.78,seed+.5*(occupancy-.41));
		vec3 lamp=mix(vec3(.61,.844,1.),vec3(1.,.709,.369),step(.51,hash(room+8.)));
		lamp=mix(lamp,vec3(1.,.534,.184),east*.69);
		lamp=mix(lamp,vec3(.63,1.,.927),west*.72);
		lamp=mix(lamp,ink,.055);
		// Trace into a three-bay office. Stop at the first floor, ceiling,
		// side partition or back wall so nearby floors have real parallax.
		float depth=1./max(.22,dot(axis,eye));
		vec2 bay=vec2(3.,1.);
		vec2 origin=fract(uv/bay)*bay;
		vec2 ray=-vec2(dot(eye,vec3(axis.z,0.,-axis.x)),eye.y)*depth*vec2(3.55/module_width,1.);
		vec2 hit=(bay*.5+sign(ray)*(bay*.5-origin))/max(abs(ray),vec2(.0001));
		float t=min(1.,min(hit.x,hit.y));
		vec2 back=origin+ray*t;
		float separator=.43+.57*smoothstep(.026,.11,min(back.x,3.-back.x));
		float ceiling=step(.994,back.y);
		float slat=ceiling*smoothstep(.09,.2,fract(back.x))*(1.-smoothstep(.024,.068+aa.y,abs(fract(t*2.35)-.5)));
		float cabinet=step(.999,t)*step(.2,fract(back.x*2.))*step(back.y,.6);
		float shade=1.-.83*smoothstep(.48+.62*blind,.59+.62*blind,f.y);
		float light=(.081+.27*seed+.078*blind+slat*1.93)*shade;
		light*=.27+.73*smoothstep(.12,.73,back.y);
		light*=1.-.61*cabinet;
		// Furniture silhouettes and louvres fade out before they become subpixel.
		float detail=1.-smoothstep(.032,.15,aa.x);
		float desk=step(.16,fract((origin.x+ray.x*.14)*.82))*step(f.y+ray.y*.14,.27+.16*blind);
		float louvre=step(.68,blind)*smoothstep(.18,.48,fract(f.y*13.));
		light*=1.-detail*max(.68*desk,.38*louvre);
		// Broken reflections of neighbouring towers roll across the curtain wall.
		float azimuth=dot(r,vec3(axis.z,0.,-axis.x));
		float tower=hash(vec2(floor(azimuth*8.),side));
		float outline=smoothstep(.04,.12,r.y-.62*tower);
		vec3 haze=mix(vec3(.011,.026,.043),vec3(.042,.038,.051),tower);
		glass+=haze*(.23+outline)*(.27+.73*pow(1.-clamp(dot(axis,eye),0.,1.),2.));
		c=glass*(.17+.76*pane)+pane*lit*lamp*light*(.21+.79*separator);
		// Reflected slit windows in the otherwise dark office floors.
		vec2 opposite=vec2(azimuth*84.,r.y*52.);
		float block=hash(floor(opposite*vec2(.33,1.))+side);
		float streak=1.-smoothstep(.035,.18,abs(fract(opposite.y)-.5));
		c+=pane*streak*step(.17,fract(opposite.x))*smoothstep(.82,.94,block)*vec3(.098,.121,.133);
		c+=ink*.012*glow;
		// Spandrels, narrow gaskets and a reflected highlight on each reveal.
		vec2 bevel=abs(min(f,1.-f)-vec2(.032,.11));
		float reveal=1.-smoothstep(.004,.012+aa.x,min(bevel.x,bevel.y*2.));
		c+=detail*reveal*(vec3(.026,.038,.057)+.047*ink*strip);
		c+=detail*vec3(.051,.058,.068)*step(f.x,.035)*strip;
		c+=west*vec3(.015,.057,.049)*(.29+strip)*pane;
		// Shadow under each projecting floor edge and light caught by its sill.
		c*=1.-.52*smoothstep(.76,1.,f.y)*detail;
		c+=vec3(.056,.067,.077)*detail*(1.-smoothstep(.008,.025,abs(f.y-.094)));
	}
	ALBEDO=c;
}
