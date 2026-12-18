shader_type spatial;
// Ribbed hydroponic foliage, shaded at the roots under the seat backs.
uniform bool fern;
void fragment(){
 float t=UV.y;
 float rib=abs(UV.x-.5)*2.;
 float center=1.-smoothstep(.012,.029+fwidth(rib),rib);
 float vein=.5+.5*cos((t-rib*.047)*134.);
 float shade=.17+.83*smoothstep(.02,.84,t);
 vec3 tip=fern?vec3(.18,.37,.025):vec3(.015,.24,.093);
 vec3 leaf=mix(vec3(.006,.038,.019),tip,shade);
 leaf*=.62+.23*vein+.28*rib;
 ALBEDO=leaf+vec3(.15,.23,.031)*center;
 ROUGHNESS=.49;
 SPECULAR=.27;
 EMISSION=leaf*shade*(.31+.46*pow(1.-abs(dot(NORMAL,VIEW)),3.));
}
