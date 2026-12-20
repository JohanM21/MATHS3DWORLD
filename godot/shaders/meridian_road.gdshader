shader_type spatial;
render_mode unshaded;
uniform sampler2D reflection_tex : filter_linear;
uniform mat4 reflection_vp;
varying vec3 world;
void vertex(){world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
float line(float d,float w){return 1.-smoothstep(w,w+max(fwidth(d),.001),abs(d));}
float hash(vec2 p){return fract(52.982*fract(dot(p,vec2(.06711,.00583))));}
float noise(vec2 p){
	vec2 i=floor(p),f=smoothstep(vec2(0.),vec2(1.),fract(p));
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.),f.x),f.y);
}
void fragment(){
	vec2 p=world.xz;
	vec2 grid=abs(mod(p+40.,80.)-40.);
	float d=min(grid.x,grid.y),along=max(grid.x,grid.y);
	float grain=noise(p*26.);
	float wear=noise(p*.73)*.57+noise(p*4.)*.29+.14*grain;
	float curb=step(6.6,d);
	float lane=step(10.,along);
	float bars=line(along-8.5,1.12)*step(d,5.9)*step(.48,fract(d*1.25));
	float edge=line(d-6.15,.064)*lane;
	float center=line(d-.13,.043)*lane;
	float studs=line(d-6.39,.058)*step(.91,fract(along*.33))*lane;
	// Street surfaces change where the 80 m grid meets a plaza or concourse.
	float docks=1.-smoothstep(-96.,-74.,p.y);
	float west=(1.-smoothstep(-96.,-75.,p.x))*(1.-docks);
	float east=smoothstep(74.,94.,p.x)*(1.-docks);
	vec2 f=abs(fract(p*vec2(.82,1.64))-.5);
	float joint=line(.5-max(f.x,f.y),.006);
	f=abs(fract(p*.42)-.5);
	joint=mix(joint,line(.5-max(f.x,f.y),.0025),west);
	f=abs(fract(p*.238)-.5);
	joint=mix(joint,line(.5-max(f.x,f.y),.0035),docks)*curb;
	float drain=line(d-6.73,.124)*step(.27,fract(along*9.));
	// Rough asphalt between tyre tracks. Worn paint, tar repairs and wet curbs.
	float grit=mix(hash(floor(p*143.)),.5,smoothstep(.004,.045,length(fwidth(p))));
	float paint=smoothstep(.25,.52,wear+.18*grit);
	float rut=line(abs(d-3.18)-.82,.22)*lane;
	float expansion=line(mod(along,4.)-2.,.011)*lane;
	vec3 base=mix(vec3(.014,.019,.023),vec3(.038,.044,.049),curb);
	base*=(.15+wear+.38*grit)*(1.-.31*rut-.42*expansion);
	base+=(vec3(.19,.23,.23)*(bars+edge)+mix(vec3(.41,.208,.027),vec3(.37,.39,.39),west)*center)*paint;
	vec3 color=mix(vec3(1.,.092,.014),vec3(.012,.52,.73),smoothstep(-.7,.7,sin(p.x*.054-p.y*.065)));
	float lamp=length(vec2(d-8.3,along-19.));
	base+=color*(studs*1.7+.076*exp(-abs(d-11.)*.72));
	base+=vec3(.127,.083,.045)*exp(-lamp*.39)*(.4+wear);
	// Tactile paving and inset bronze curb trim around the station blocks.
	vec2 dot_grid=fract(vec2(d,along)*12.)-.5;
	float dots=1.-smoothstep(.19,.32,length(dot_grid));
	base+=line(d-8.68,.145)*lane*vec3(.132,.076,.027)*(.3+.7*dots)*paint;
	base+=line(d-6.57,.026)*vec3(.16,.154,.118)*wear;
	float downtown=1.-max(east,max(west,docks));
	float shadow=1.;
	if(downtown>0. && d>5.){
		// Project each room's own lamp colour past its threshold. Match the
		// four rotated facades, shutter pattern and terminal bays in meridian.gd.
		vec2 local=mod(p,80.)-40.;
		bool across=grid.x<grid.y;
		float u=across?-sign(local.x)*local.y:sign(local.y)*local.x;
		int face=across?(local.x>0.?1:3):(local.y>0.?0:2);
		int id=int(floor(p.x/80.)+2.)*4+int(floor(p.y/80.)+2.);
		int k=id*4+face;
		int bay=int(floor((u+20.)*.1));
		bool terminal=(id==7 && face!=1)||(id==11 && face!=2);
		int shop=(k*5+bay+id*3)%6;
		if(terminal){
			shop=id==7?(bay==0?0:(bay==3?3:6)):(bay==0?1:(bay==1?7:bay+2));
		}
		vec3 hue=vec3(1.,.32,.047);
		if(shop==1 || shop==7) hue=vec3(.17,.77,1.);
		if(shop==4) hue=vec3(.075,.24,1.);
		if(shop==2) hue=vec3(1.,.095,.035);
		if(shop==3 || shop==6) hue=vec3(1.,.69,.29);
		float x=abs(mod(u,10.)-5.);
		float spill=(1.-smoothstep(3.,5.,x))*smoothstep(5.,14.,d);
		spill*=1.-.43*exp(-abs(x-2.37)*3.);
		if(abs(u)<20. && (terminal || (k+bay)%7!=0)){
			base+=downtown*hue*spill*(.044+.155*wear);
		}
		float ao=smoothstep(12.81,14.,d);
		if(!terminal){
			// Ground contact around the lamp, bollards and passenger shelters.
			float seats=length(vec2(max(0.,abs(u-13.6)-2.36),d-8.1));
			float posts=length(vec2(mod(u+1.,2.)-1.,d-7.6));
			ao=max(ao,.82*exp(-seats*1.7));
			ao=max(ao,.88*exp(-length(vec2(u+21.,d-9.))*2.5));
			if(u>-17. && u< -9.) ao=max(ao,.86*exp(-posts*4.));
		}
		shadow*=1.-downtown*.82*ao;
	}
	// Loading positions, diagonal keep-clear stripes and worn epoxy concrete.
	if(docks>0.){
		float hatch=line(fract((p.x+p.y)*.71)-.5,.165);
		float box=step(9.9,along)*line(d-10.5,1.56);
		float code=line(d-12.31,.085)+line(d-8.72,.085);
		float cross=line(along-5.73,1.14)*step(d,6.);
		base+=docks*(vec3(.076,.062,.047)*(.47+wear)*curb+
			vec3(.48,.217,.022)*(hatch*(box+cross)+code*lane)*paint);
		base+=docks*vec3(.29,.103,.012)*exp(-abs(d-13.)*.39)*(.45+.46*cos(along*.457));
	}
	// Cut-stone tiles, brass inlays and a soft contact shadow around the orrery.
	if(west>0.){
		vec2 garden=p-vec2(-120.,40.);
		float r=length(garden);
		float ring=line(r-7.,.066)+line(r-7.35,.037)+line(r-12.2,.09)+line(r-21.87,.058);
		float band=line(d-7.4,.08)+line(d-7.79,.022);
		float stone=hash(floor(p*.42));
		base+=west*curb*(vec3(.107,.124,.116)*(.38+.27*stone+.41*wear)+
			vec3(.52,.265,.069)*(ring+band)*paint);
		base+=vec3(.017,.187,.136)*exp(-abs(r-6.46)*.84);
		base*=.47+.53*smoothstep(6.39,7.56,r);
		float pillar=length(vec2(abs(garden.x)-22.,abs(garden.y)-22.));
		base+=vec3(.31,.185,.054)*exp(-pillar*.44);
		vec2 quad=vec2(min(abs(garden.x),abs(garden.y)),max(abs(garden.x),abs(garden.y)));
		float planter=length(max(abs(quad-vec2(16.,22.))-1.29,0.));
		float bench=length(max(abs(quad-vec2(9.7,15.))-vec2(2.61,.62),0.));
		shadow*=1.-.83*exp(-min(min(planter,bench),max(0.,pillar-.5))*1.78);
	}
	// Coloured spill under the arcade ceiling, with a central aisle and
	// service borders. Keep the cross streets continuous at the entrances.
	if(east>0.){
		float aisle=abs(p.x-120.);
		float side_lane=step(11.,grid.y)*(1.-smoothstep(6.8,8.34,aisle));
		float passage=1.-smoothstep(23.6,26.,abs(p.y-40.));
		float dots_row=pow(.5+.5*cos(p.y*.835),3.);
		vec3 light=mix(vec3(.34,.082,.026),vec3(.438,.028,.102),passage);
		base+=side_lane*(.21+.53*wear+.22*dots_row)*light*(.3+.64*smoothstep(.0,4.7,aisle));
		base+=side_lane*vec3(.41,.207,.158)*line(aisle-3.63,.042)*paint;
		float arches=exp(-abs(p.y)*.097)*(.71+.24*cos((p.x-98.)*.585));
		base+=east*vec3(.234,.021,.063)*arches*(.5+wear);
		base+=east*vec3(.19,.025,.018)*line(d-7.72,.85)*lane;
	}
	vec4 clip=reflection_vp*vec4(world,1.);
	vec2 uv=clip.xy/max(.001,clip.w)*vec2(.5,-.5)+.5;
	float puddle=smoothstep(.47,.67,wear+.05*rut);
	// Thin runoff along the gutters and cast iron access covers near crossings.
	puddle=max(puddle,line(d-6.46,.13)*smoothstep(.22,.51,wear));
	vec2 cover=vec2(d-1.42,along-13.);
	float radius=length(cover);
	float grate=line(dot(cover,vec2(1.,1.))-.09*round(dot(cover,vec2(1.,1.))/.09),.012);
	base=mix(base,vec3(.026,.032,.043)*(.5+grit)*(1.-.7*grate),line(radius,.43));
	base+=vec3(.087,.098,.115)*line(radius-.42,.015);
	// Recessed guidance lights move in opposite directions on each side.
	float side=grid.x<grid.y ? sign(mod(p.x+40.,80.)-40.) : -sign(mod(p.y+40.,80.)-40.);
	float travel=grid.x<grid.y ? p.y : p.x;
	float pulse=pow(.5+.5*cos(.48*travel*side+TIME*3.),8.);
	base+=vec3(.018,.58,.96)*pulse*lane*line(d-5.77,.043)*step(.32,fract(travel*.77));
	base+=vec3(.009,.058,.11)*pulse*lane*exp(-abs(d-5.77)*5.);
	float blur=.002+(.017+.015*grain)*(1.-puddle);
	uv.y+=(wear+grit*.105-.55)*blur*1.15;
	vec2 o=vec2(.0015*grain,blur);
	vec3 reflected=texture(reflection_tex,uv).rgb*.4;
	reflected+=.3*(texture(reflection_tex,uv-o).rgb+texture(reflection_tex,uv+o).rgb);
	float fresnel=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),2.);
	ALBEDO=(base+reflected*(.032+.21*fresnel+.15*puddle)*(.52+.21*grain+.07*grit)*(1.-.4*curb))*(1.-joint*.77)*(1.-drain*.83)*shadow;
}
