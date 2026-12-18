shader_type spatial;
render_mode unshaded;
uniform int finish;
varying vec3 p;
varying vec3 n;
void vertex(){
 p=VERTEX;
 n=NORMAL;
}
float hash(vec2 v){
 vec3 q=fract(v.xyx*vec3(.1031,.103,.0973));
 q+=dot(q,q.yzx+33.33);
 return fract((q.x+q.y)*q.z);
}
float mask(float v,float a,float b,float aa){
 return smoothstep(a-aa,a+aa,v)*(1.-smoothstep(b-aa,b+aa,v));
}
void fragment(){
 // Align glazing with each face, including chamfered and cylindrical corners.
 vec3 view=normalize((INV_VIEW_MATRIX*vec4(VIEW,0.)).xyz);
 vec3 axis=normalize(vec3(n.z,0.,-n.x)+vec3(.00001,0.,0.));
 float x=dot(axis,p);
 float side=dot(n,p);
 vec3 ray=reflect(-view,n);
 float layer=smoothstep(115.,320.,-p.z);
 float tint=hash(floor(vec2(side,side*.13)));
 // Local light pollution from the media district fades into violet at altitude.
 vec3 district=mix(vec3(.013,.29,.12),vec3(.38,.014,.115),smoothstep(-.6,.6,cos((p.x-7.)*.056)));
 district=mix(district,vec3(.34,.102,.008),smoothstep(41.,71.,p.x));
 vec3 fog=mix(vec3(.065,.04,.14),district*.63,exp(-abs(p.y-27.)*.029));
 float lower=exp(-abs(p.y-7.)*.041);
 float streak=pow(.5+.5*sin(ray.x*35.+ray.z*9.),8.);
 vec3 sky=mix(vec3(.009,.019,.036),vec3(.056,.116,.17),smoothstep(.0,.85,ray.y));
 vec3 reflected=sky*(.36+tint*.54+streak*.32)+fog*lower*.57;
 vec3 col=reflected;
 if(finish==2 || abs(n.y)>.73){
  vec2 panel=vec2(x*.55,p.y*1.1);
  vec2 joint=abs(fract(panel)-.5);
  float ao=1.-.49*step(.456,max(joint.x,joint.y));
  col=(sky*(.44+hash(floor(panel))*.24)+fog*.23*lower)*ao;
  col+=vec3(.09,.046,.017)*exp(-abs(p.y-18.)*.56);
 }else if(finish==1){
  // Parallax on the recessed console bank and warm overhead luminaires.
  float inside=x-dot(view,axis)*1.6;
  float deck=1.-UV.y-view.y*.13;
  float monitor=mask(fract(inside*1.27),.09,.86,.05);
  float glow=hash(vec2(floor(inside*.88),floor(p.y*.14)));
  float screen=monitor*mask(deck,.14,.28+.16*glow,.026);
  float lamp=mask(fract(inside*.34),.1,.86,.04)*mask(deck,.77,.824,.027);
  col=reflected*.79+vec3(.006,.026,.046);
  col+=mix(vec3(.003,.22,.07),vec3(.28,.023,.09),step(0.,p.x))*exp(-abs(deck-.27)*6.);
  col*=.42+.58*mask(fract(inside*.42),.065,.97,.024);
  col+=mix(vec3(.055,1.,.39),vec3(1.,.51,.19),step(.68,glow))*screen*glow;
  col+=vec3(1.,.76,.46)*lamp*.93;
  float bars=mask(fract(inside*3.8),.07,.2,.04);
  col+=vec3(.29,.64,.77)*screen*(bars+.5*step(.74,fract(deck*24.)));
  col+=vec3(.13,.21,.31)*streak*mask(deck,.31,.93,.12);
  col*=.5+.5*mask(fract(inside*.77),.066,.93,.02);
 }else{
  vec2 uv=vec2(x/1.49,p.y/3.15);
  vec2 f=fract(uv);
  vec2 aa=clamp(fwidth(uv)*.43,vec2(.012),vec2(.22));
  float pane=mask(f.x,.06,.94,aa.x)*mask(f.y,.16,.91,aa.y);
  vec2 room=floor(uv/vec2(4.,1.));
  float suite=hash(room+floor(side));
  float occupancy=smoothstep(.31+.4*tint,.48+.4*tint,suite);
  float blind=hash(floor(uv)+31.);
  float ceiling=mask(f.y,.73,.85,aa.y);
  float shade=1.-.74*smoothstep(.39+.53*blind,.52+.53*blind,f.y);
  float divider=mask(fract(uv.x*.5-dot(view,axis)*.5),.05,.94,aa.x);
  vec3 bulb=mix(vec3(.51,.68,.88),vec3(1.,.48,.19),step(.54,hash(room+3.)));
  bulb=mix(bulb,district*3.6,step(.67,tint));
  float interior=(.038+blind*.32+ceiling*.88)*shade*(.31+.69*divider);
  col=reflected*(.12+.55*pane)+bulb*interior*occupancy*pane;
  col+=district*exp(-abs(p.y-28.)*.034)*(.14+1.23*streak)*pane;
 }
 ALBEDO=mix(col,fog,.57*layer+.15*lower);
}
