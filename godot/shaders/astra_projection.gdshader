shader_type spatial;
render_mode unshaded, cull_back, blend_mix;
varying vec3 local;
uniform bool plume=false;
uniform vec3 accent : source_color;
void vertex(){local=VERTEX;}
void fragment(){
 float rim=pow(1.-abs(dot(NORMAL,VIEW)),2.);
 float line=.5+.5*sin(local.y*340.-TIME*6.);
 float pulse=exp(-40.*abs(fract(local.y*.38-TIME*.23)-.5));
 ALBEDO=accent*(.32+rim+line*.45+pulse);
 ALPHA=.61+rim*.27;
 if(plume){
 float h=clamp(local.y*.125+.5,0.,1.);
 ALBEDO=mix(accent,vec3(.83,.95,1.),h*h)*2.;
 ALPHA=h*h*(.73+.16*sin(TIME*34.+local.y*4.));
 }
}


