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
	vec2 f=abs(fract(p*vec2(.82,1.64))-.5);
	float joint=line(.5-max(f.x,f.y),.006)*curb;
	float drain=line(d-6.73,.124)*step(.27,fract(along*9.));
	// Rough asphalt between tyre tracks. Worn paint, tar repairs and wet curbs.
	float grit=hash(floor(p*143.));
	float paint=smoothstep(.25,.52,wear+.18*grit);
	float rut=line(abs(d-3.18)-.82,.22)*lane;
	float expansion=line(mod(along,4.)-2.,.011)*lane;
	vec3 base=mix(vec3(.008,.011,.014),vec3(.022,.028,.031),curb);
	base*=(.15+wear+.38*grit)*(1.-.31*rut-.42*expansion);
	base+=(vec3(.19,.23,.23)*(bars+edge)+vec3(.65,.31,.021)*center)*paint;
	vec3 color=mix(vec3(1.,.092,.014),vec3(.012,.52,.73),smoothstep(-.7,.7,sin(p.x*.054-p.y*.065)));
	float lamp=length(vec2(d-8.3,along-19.));
	base+=color*(studs*1.7+.034*exp(-abs(d-11.)*.72));
	base+=vec3(.127,.083,.045)*exp(-lamp*.46)*(.4+wear);
	base*=1.-.83*smoothstep(12.,14.,d);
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
	float blur=.001+(.009+.016*grain)*(1.-puddle);
	uv.y+=(wear+grit*.22-.6)*blur*1.6;
	vec2 o=vec2(.0015*grain,blur);
	vec3 reflected=texture(reflection_tex,uv).rgb*.4;
	reflected+=.3*(texture(reflection_tex,uv-o).rgb+texture(reflection_tex,uv+o).rgb);
	float fresnel=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),2.);
	ALBEDO=(base+reflected*(.021+.22*fresnel+.25*puddle)*(.36+.35*grain+.21*grit)*(1.-.48*curb))*(1.-joint*.77)*(1.-drain*.83);
}
