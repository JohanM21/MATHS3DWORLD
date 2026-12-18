shader_type spatial;
render_mode unshaded,blend_add,cull_back,depth_draw_never;
// Orbital traffic model with great circles, a terminator and lit ground cells.
varying vec3 local;
uniform vec3 accent : source_color;
void vertex(){local=VERTEX;}
void fragment(){
 vec3 p=normalize(local);
 float u=atan(p.z,p.x+.00001)+TIME*.14;
 float v=asin(clamp(p.y,-1.,1.));
 float grid=step(.92,fract(u*3.8197))+step(.92,fract(v*3.8197));
 float rim=pow(1.-abs(dot(NORMAL,VIEW)),2.);
 float land=sin(u*5.+sin(v*9.))+sin(v*6.+sin(u*4.))+.55*cos(13.*u+v*15.);
 float city=step(.78,land)*step(.34,fract(u*19.1))*step(.3,fract(v*19.1));
 float arc=1.-smoothstep(.01,.033,abs(v-.68*sin(u)));
 ALBEDO=accent*(.08+.54*grid+city*1.24+rim*1.85)+vec3(1.,.61,.12)*arc;
 ALPHA=.78;
}
