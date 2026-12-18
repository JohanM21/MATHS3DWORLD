shader_type spatial;
render_mode unshaded;
// Curved fan blades turn behind a fixed radial safety grille.
instance uniform vec3 accent : source_color;
void fragment(){
 vec2 p=UV*2.-1.;
 float r=length(p);
 if(r>.998){discard;}
 float angle=atan(p.y,p.x+.0001)/6.2831853;
 float blade=fract(18.*angle+TIME*1.25+r*r*1.62);
 float glint=smoothstep(.03,.61,blade)*(1.-smoothstep(.59,.71,blade));
 vec3 metal=vec3(.11,.18,.27);
 vec3 col=metal*(.09+.84*glint)*smoothstep(.12,.42,r);
 float mesh=step(.93,fract(r*12.));
 float brace=step(.95,fract(angle*12.));
 col=mix(col,metal*.58,max(mesh,brace));
 if(r<.21){col=metal*(.3+.54*r);}
 col+=accent*(1.-smoothstep(.006,.017,abs(r-.22)));
 col+=accent*(1.-smoothstep(.009,.02,abs(r-.951)))*step(.15,fract(angle*12.));
 ALBEDO=col;
}
