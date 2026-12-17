shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform bool iris = false;
uniform vec3 plasma;
varying vec3 pos;
void vertex(){
	pos = VERTEX;
}
void fragment(){
	vec3 n = normalize(NORMAL);
	float edge = pow(clamp(1.-abs(dot(n,VIEW)),0.,1.),3.);
	vec3 ray = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,n);
	float gloss = pow(abs(ray.y),12.);
	vec3 metal = vec3(.009,.013,.043)+vec3(.11,.18,.35)*(gloss+.2+edge);
	if(iris){
		// A segmented aperture with a contracting vertical slit on both faces.
		vec2 q = pos.xy;
		float r = length(q);
		float a = atan(q.y,q.x);
		float teeth = .5+.5*cos(a*48.+TIME*2.);
		float fibers = .5+.5*cos(a*96.+sin(r*18.-TIME*3.));
		float slit = length(q*vec2(4.+sin(TIME*2.),1.));
		vec3 inner = mix(plasma,vec3(3.,.09,.55),smoothstep(.26,.72,r));
		vec3 col = inner*(.27+.54*fibers+1.6*exp(-18.*abs(slit-.56)));
		col *= smoothstep(.49,.54,slit);
		metal = mix(col,metal,smoothstep(.64,.68,r));
		metal += plasma*(exp(-80.*abs(r-.73))+teeth*exp(-38.*abs(r-.82)));
		metal += vec3(.5,.8,1.)*pow(max(0.,dot(n,normalize(vec3(-.4,.52,.76)))),90.);
	}else{
		// UVs run from the spine to the perimeter of each cut facet.
		float seam = min(UV.x,1.-UV.x);
		float charge = fract(UV.y-TIME*.37);
		float trace = 1.-smoothstep(.018,.035+fwidth(seam),seam);
		float stripe = 1.-smoothstep(.012,.026+fwidth(seam),abs(seam-.112));
		float glyph = step(.58,fract(UV.y*21.))*step(.26,seam)*step(seam,.37);
		metal += plasma*(trace*.42+stripe*pow(charge,3.)+glyph*.25);
		metal += vec3(2.,.035,.42)*smoothstep(.83,1.,UV.y);
	}
	ALBEDO = metal;
}
