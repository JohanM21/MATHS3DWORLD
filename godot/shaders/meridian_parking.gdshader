shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, fog_disabled;

// Local coordinates follow the direction of the car on either curb.
void fragment(){
	vec2 p=(UV-.5)*vec2(16.,5.);
	vec2 outside=max(abs(p)-vec2(1.86,.697),vec2(0.));
	float contact=1.-smoothstep(.0,.97,length(outside));
	float tyre=1.-smoothstep(.0,.376,length(abs(p)-vec2(1.55,.93)));
	float head=max(0.,-p.x-2.37);
	float tail=max(0.,p.x-2.35);
	float pool=abs(abs(p.y)-.57);
	float beam=exp(-pool*pool/(.036+.22*head))*smoothstep(.0,1.1,head)*exp(-head*.53);
	float brake=exp(-pool*pool/(.095+.22*tail))*smoothstep(.0,.45,tail)*exp(-tail*1.63);
	vec3 color=vec3(.39,.64,.78)*beam+vec3(.9,.021,.006)*brake;
	ALBEDO=color+vec3(.001,.002,.003);
	ALPHA=max(.88*contact,.98*tyre)+(.63*beam+.62*brake)*(1.-contact);
}
