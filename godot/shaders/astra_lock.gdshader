shader_type spatial;
render_mode unshaded;
// Paired panes share one clearance scanner across the central door seam.
instance uniform vec3 accent : source_color;
instance uniform bool selected = false;
void fragment(){
 vec2 p=(UV-.5)*vec2(3.35,1.24);
 float r=length(p);
 float angle=atan(p.y,p.x+.0001);
 float stroke=1.-smoothstep(.007,.023,abs(r-.41));
 float ticks=step(.46,r)*step(r,.535)*step(.66,fract(angle*12.73));
 float sector=step(.31,r)*step(r,.37)*step(.67,fract(angle*.477-TIME*.18));
 float scan=exp(-abs(p.y-.52*sin(TIME*1.7))*26.);
 float grid=step(.96,fract(p.x*7.))+step(.96,fract(p.y*7.));
 float marks=step(.73,abs(p.x))*step(abs(p.x),1.46)*step(abs(p.y),.08)*step(.55,fract((abs(p.x)+p.y)*6.+TIME));
 vec3 led=selected?vec3(.006,.51,1.8):accent;
 ALBEDO=vec3(.006,.021,.043)+led*1.7*(stroke+ticks*.67+sector+marks+.043*grid+.17*scan);
 if(selected){
  float chevron=fract(abs(p.x)*2.1-abs(p.y)*1.8+TIME*1.37);
  ALBEDO+=led*(.28+step(.71,chevron)*step(.66,abs(p.x))*step(abs(p.y),.37));
 }
 ALBEDO+=vec3(1.,.22,.04)*step(.86,abs(p.x))*step(.965,fract(p.x*9.))*step(.39,abs(p.y));
}
