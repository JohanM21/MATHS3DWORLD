shader_type spatial;
render_mode unshaded, cull_disabled;
instance uniform vec4 accent : source_color = vec4(0.1,0.8,1.0,1.0);
varying vec3 radial;

void vertex() {
	radial = normalize(VERTEX);
}

void fragment() {
	vec2 p = abs(UV-0.5)*2.0;
	float border = max(p.x,p.y);
	float incidence = abs(dot(NORMAL,VIEW));
	vec3 n = mat3(INV_VIEW_MATRIX)*NORMAL;
	vec3 reflection = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
	float shine = pow(max(0.0,dot(reflection,normalize(vec3(-0.3,0.8,0.5)))),20.0);
	vec3 metal = vec3(0.025,0.042,0.075)*(0.5+abs(n.y))+vec3(0.43,0.58,0.7)*(shine+0.28*pow(1.0-incidence,3.0));
	vec3 hue = accent.rgb;
	float phase = atan(radial.z,radial.x)*6.0-TIME*2.6;
	float pulse = pow(max(0.0,cos(phase)),12.0);
	vec3 col = metal;
	if (COLOR.r > 0.5) {
		// Twin conductors with a dark channel between them.
		col += hue*(1.15+3.2*pulse)*step(0.31,p.y)*step(p.y,0.78);
		col += vec3(0.36,0.8,1.0)*step(0.93,p.x);
	} else {
		// Recessed photovoltaic wafers in a polished titanium surround.
		vec2 grid = UV*vec2(12.,6.);
		vec2 lines = abs(fract(grid)-0.5);
		float seam = smoothstep(0.42,0.49,max(lines.x,lines.y));
		float bevel = max(border,(p.x+p.y)*0.555);
		if (bevel > 1.0) discard;
		if (bevel < 0.79) {
			col = metal*0.36+vec3(0.003,0.013,0.046)+0.085*hue*seam;
			col += vec3(0.08,0.26,0.31)*pow(1.0-incidence,4.0);
		}
		col += vec3(0.23,0.35,0.44)*step(0.95,bevel);
		col += hue*(0.65+1.8*pulse)*step(0.82,p.y)*step(p.y,0.89)*step(p.x,0.74);
		col += vec3(2.4,0.48,0.07)*step(0.83,p.x)*step(p.x,0.9)*step(p.y,0.42)*step(0.,sin(44.*UV.y));
	}
	ALBEDO = col;
}
