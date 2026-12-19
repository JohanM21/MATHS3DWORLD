shader_type spatial;
render_mode unshaded, fog_disabled;
uniform sampler2D clouds : repeat_enable, filter_linear_mipmap;
void fragment(){
	vec2 p = UV * vec2(36.,200.);
	// Counterflow bends the colour bands independently of the star field.
	float t = TIME * .036;
	float n = texture(clouds,p*.027+vec2(t,-t*.47)).r;
	float w = texture(clouds,p*.046+vec2(n*.18-t*.38,t)).r;
	float mist = texture(clouds,p*.087+vec2(w*.13,t*.6)).r;
	float hue = .034*p.x+.021*p.y+.52*n+.26*w+t+
		.19*sin(.35*p.y+3.*w-TIME*.32);
	vec3 rainbow = .5+.5*cos(6.283185*(hue+vec3(0.,.667,.333)));
	// Keep the centre dark behind the type. Stretch reflected colour along the edges.
	float x = p.x-18.;
	vec3 tint = mix(vec3(1.,.035,.33),vec3(.02,.58,1.),smoothstep(-6.,6.,x));
	float spill = pow(abs(x)/18.,3.)*(.25+.75*mist);
	vec3 col = vec3(.001,.003,.009)+rainbow*rainbow*(.003+.026*w*w);
	col += tint*(spill*.26+.045*smoothstep(.58,.85,n*.6+mist*.4));
	// Pinpoints and diffraction spikes fade into the distance.
	vec2 grid = p*1.7;
	vec2 id = floor(grid);
	vec2 h = fract(sin(vec2(dot(id,vec2(23.1,83.5)),dot(id,vec2(71.3,11.9))))*4337.);
	vec2 d = abs(fract(grid)-.2-.6*h);
	float star = exp(-85.*length(d)) + exp(-19.*length(d)-110.*min(d.x,d.y));
	col += vec3(.15,.32,.5)*star*(.6+.4*sin(TIME*2.+h.x*56.))*(1.-smoothstep(.04,.25,fwidth(grid.y)));
	ALBEDO = col;
}
