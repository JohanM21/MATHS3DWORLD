shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never;
instance uniform vec4 tint;
void fragment(){
	// Grazing incidence catches the sky and passing neon. The window stays
	// transparent head on, preserving real parallax between shelves.
	vec3 r=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
	float facing=clamp(dot(NORMAL,VIEW),0.,1.);
	float fresnel=pow(1.-facing,3.);
	float bands=pow(.5+.5*cos(r.x*18.+r.z*15.+UV.x*3.),21.);
	float edge=min(min(UV.x,1.-UV.x)*2.26,min(UV.y,1.-UV.y));
	float seal=1.-smoothstep(.006,.013,edge);
	float etching=(1.-smoothstep(.002,.003,abs(UV.y-.651)))*step(.52,fract(UV.x*49.));
	float film=exp(-abs(r.y-.43)*81.);
	vec3 reflection=mix(vec3(.028,.059,.095),tint.rgb*.47,bands*.78);
	ALBEDO=mix(reflection+vec3(.63,.86,1.)*film,vec3(.014,.019,.027),seal)+etching*.53;
	ALPHA=clamp(.055+fresnel*.47+bands*.068+seal*.88+film*.24+etching*.34,.0,.98);
}
