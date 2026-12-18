shader_type spatial;
render_mode unshaded;
// Live orbital traffic scope with a fading radar sweep and beacon returns.
uniform vec3 accent : source_color;
void fragment(){
 vec2 p=(UV-.5)*vec2(1.,1.4);
 float d=length(p);
 float a=atan(p.y,p.x);
 float trail=mod(TIME*.87-a,6.28318);
 float ring=1.-smoothstep(.006,.014,abs(fract(d*8.+.5)-.5)*.125);
 float grid=step(.954,max(fract(p.x*12.),fract(p.y*12.)));
 vec3 c=vec3(.006,.025,.048)+vec3(.012,.065,.09)*grid;
 if(d<.46){
  c+=accent*(.46*ring+exp(-trail*3.));
  c+=accent*step(.962,fract((a+3.14159)*10.186))*step(.408,d);
  for(int i=1;i<7;i++){
   float t=float(i)*2.399+TIME*.034;
   vec2 ship=vec2(cos(t),sin(t))*(.09+.05*float(i));
   c+=vec3(1.,.51,.1)*(1.-smoothstep(.008,.025,length(p-ship)));
  }
 }
 ALBEDO=c*(.96+.04*sin(UV.y*540.));
}
