shader_type sky;

// Static orbital lanes high above the haze. No per-frame radiance updates.
float hash(vec2 p){
	vec3 q=fract(p.xyx*vec3(.1031,.103,.0973));
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
void sky(){
	vec3 d=EYEDIR;
	float h=max(0.,d.y);
	vec3 sky=mix(vec3(.066,.113,.155),vec3(.004,.012,.034),smoothstep(.0,.79,h));
	// Sunset reflected from the open western skyline above the gardens.
	float dusk=pow(max(0.,dot(d,normalize(vec3(-1.,.14,.36)))),6.);
	sky+=vec3(.59,.236,.13)*dusk*(1.-smoothstep(.14,.66,h));
	sky+=vec3(.24,.041,.088)*pow(max(0.,d.x),4.)*exp(-4.*h);
	vec2 uv=SKY_COORDS*vec2(1280.,640.);
	float star=hash(floor(uv));
	float distance_px=length(fract(uv)-.5);
	sky+=vec3(.6,.81,1.)*pow(star,34.)*(1.-smoothstep(.01,.29,distance_px))*smoothstep(.045,.5,h);
	float orbit=dot(d,normalize(vec3(.22,.91,-.36)));
	float ring=abs(orbit-.83);
	float lights=pow(.5+.5*cos(dot(d,vec3(963.,0.,271.))),9.);
	sky+=vec3(.29,.57,.72)*(.32+lights)*(
		.5*exp(-ring*690.)+.26*exp(-abs(ring-.018)*730.)+.15*exp(-abs(ring-.022)*860.));
	float moon=length(d-normalize(vec3(.043,.465,-1.)));
	sky+=vec3(.52,.81,1.)*(.032/(.012+moon*moon*34.)+2.6*(1.-smoothstep(.022,.024,moon)));
	COLOR=sky;
}
