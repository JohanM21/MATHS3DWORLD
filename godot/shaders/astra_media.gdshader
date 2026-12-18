shader_type spatial;
render_mode unshaded;
// Vertical LED installations. One procedural campaign per tower.
uniform vec3 ink : source_color;
uniform int campaign;
float stroke(float d,float w){
 return 1.-smoothstep(w,w+max(fwidth(d)*.7,.003),abs(d));
}
void fragment(){
 vec2 p=(UV-.5)*vec2(1.,1.95);
 float t=TIME*.41;
 vec3 c=ink*(.032+.13*exp(-abs(p.x)*4.));
 float line=stroke(abs(p.x)-.466,.005)+stroke(abs(p.y)-.944,.004);
 float ticks=step(.38,abs(p.x))*step(.69,fract(p.y*18.));
 c+=ink*(line*.53+ticks*.42);
 if(campaign==1 || campaign==4){
  // Double helix with travelling sequencing bands.
  float phase=p.y*6.4+t;
  float strand=abs(.31*sin(phase));
  float ladder=step(abs(p.x),strand)*stroke(fract(p.y*18.)-.5,.065);
  float pulse=exp(-19.*abs(fract(p.y*.56-t*.2)-.5));
  c+=ink*(stroke(abs(p.x)-strand,.024)+.54*ladder+.4*pulse);
  c+=vec3(.69,1.,.11)*stroke(p.x-.31*sin(phase),.009);
 }else if(campaign==2){
  // Solar disc above a receding perspective grid.
  vec2 q=p+vec2(0.,.26);
  float r=length(q);
  float slats=step(.29,fract(p.y*16.+t))+.4;
  c+=mix(vec3(1.7,.49,.027),ink,smoothstep(-.63,.18,p.y))*(1.-smoothstep(.38,.4,r))*slats;
  c+=ink*(.49*exp(-7.*abs(r-.4))+stroke(p.y-.18,.017));
  float z=1./max(.16,p.y+.01);
  c+=ink*step(.18,p.y)*.45*(stroke(fract(z*1.1+t)-.5,.04)+stroke(fract(z*p.x*5.)-.5,.037));
 }else{
  vec2 q=p*vec2(1.,.61);
  float a=atan(q.y,q.x+.00001);
  float d=length(q);
  for(int j=0;j<7;j++){
   float v=float(j);
   float r=.18+.029*v+.062*sin(a*5.+v*.59+t);
   c+=ink*stroke(d-r,.005)*.79;
  }
  c+=ink*exp(-13.*d);
 }
 ALBEDO=c*(.89+.11*cos(UV.y*280.));
}
