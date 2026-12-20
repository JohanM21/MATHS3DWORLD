shader_type spatial;
render_mode unshaded, cull_disabled;

// A travelling spectrum on ceramic LED cells between structural collars.
void fragment(){
	vec2 panel=UV*vec2(57.,16.);
	vec2 edge=abs(fract(panel)-.5);
	vec2 seam=smoothstep(vec2(.432),vec2(.497),edge);
	float t=floor(panel.y)*.112+TIME*.093+floor(panel.x)*.012;
	vec3 band=.5+.5*cos(6.28318*(t+vec3(.0,.68,.38)));
	vec3 lamp=mix(vec3(.045,.31,1.55),vec3(2.2,.063,.17),band.r);
	lamp=mix(lamp,vec3(.94,1.13,1.27),band.b*.95);
	float chase=exp(-abs(fract(UV.x-TIME*.27)-.5)*39.);
	ALBEDO=lamp*(.7+chase*.9)*(1.-max(seam.x,seam.y)*.96);
}
