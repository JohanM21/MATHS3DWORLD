shader_type spatial;
render_mode unshaded,blend_add,depth_draw_never;
// Low-profile ground illumination shares the ship's approach and departure phase.
instance uniform float altitude;
instance uniform float departure;
void fragment(){
 vec2 p=UV*2.-1.;
 float r=length(p);
 float a=atan(p.y,p.x+.0001);
 float live=smoothstep(.0,.6,altitude);
 vec3 state=mix(vec3(.016,1.,.31),mix(vec3(1.,.39,.02),vec3(1.,.015,.15),departure),live);
 float dash=step(.28,fract(a*6.366-TIME*1.2*live));
 float ring=1.-smoothstep(.006,.022,abs(r-.836));
 float heat=exp(-r*r*4.)*live*exp(-altitude*.14);
 ALBEDO=state*(ring*dash*2.+exp(-abs(r-.84)*17.)*.35)+vec3(.38,.57,1.)*heat;
 ALPHA=1.-smoothstep(.92,1.,r);
}
