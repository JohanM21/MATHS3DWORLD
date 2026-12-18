shader_type spatial;
render_mode unshaded;
// Inset ceiling orrery. All paths and markers share a single draw per disc.
float hash(vec2 p){
 vec3 q=fract(p.xyx*vec3(.1031,.103,.0973));
 q+=dot(q,q.yzx+33.33);
 return fract((q.x+q.y)*q.z);
}
float line(float d,float w,float aa){
 return 1.-smoothstep(w,w+aa,abs(d));
}
void fragment(){
 vec2 p=UV*2.-1.;
 float r=length(p);
 if(r>.998){discard;}
 float a=atan(p.y,p.x+.00001);
 float aa=max(.0006,fwidth(r));
 vec3 ice=vec3(.013,1.15,.42);
 vec3 sun=vec3(2.1,.56,.056);
 vec3 col=vec3(.003,.012,.029)+ice*.055*(1.-r);
 vec2 sky=p*48.;
 float star=hash(floor(sky));
 col+=vec3(.46,.69,1.)*step(.91,star)*line(length(fract(sky)-.5),.05,.08)*star;
 // Solar corona with a slowly rotating filament structure.
 float flare=.51+.22*cos(a*7.+TIME*.18)+.21*cos(a*13.-TIME*.25)+.06*cos(a*31.);
 col+=sun*(exp(-r*11.)*(1.+flare)+line(r-.085,.004,aa)+.7*line(r,.079,aa));
 col+=ice*.13*line(fract(a*1.91+.5)-.5,.002,.006)*smoothstep(.2,.52,r);
 for(int i=0;i<7;i++){
  float k=float(i);
  float orbit=.19+k*.101;
  float bearing=k*2.39+TIME*(.27/(k+1.));
  float d=length(p-orbit*vec2(cos(bearing),sin(bearing)));
  vec3 c=i==2||i==4?sun:mix(vec3(.09,.47,1.53),ice,k/6.);
  col+=c*(.44*line(r-orbit,.0013,aa)+line(d,.013,aa)+.75*line(d-.031,.002,aa)+.33*exp(-48.*d));
 }
 float tick=abs(fract(a*19.0986+.5)-.5);
 float major=step(.93,cos(a*24.));
 col+=ice*(line(r-.862,.002,aa)+line(r-.965,.003,aa));
 col+=mix(ice,sun,major)*line(tick,.045,.095)*line(r-.911,.016+.022*major,aa);
 col+=ice*.16*exp(-abs(r-.977)*32.);
 ALBEDO=col;
}
