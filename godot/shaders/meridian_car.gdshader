shader_type spatial;
render_mode unshaded, cull_disabled;
instance uniform vec4 enamel : source_color;
uniform sampler2D district : source_color, repeat_enable, filter_linear_mipmap;
varying vec3 pos;
void vertex(){pos=VERTEX;}

void fragment(){
	vec3 n=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
	vec3 v=normalize(mat3(INV_VIEW_MATRIX)*VIEW);
	n*=dot(n,v)<0.?-1.:1.;
	vec3 r=reflect(-v,n);
	float rim=pow(1.-clamp(dot(n,v),0.,1.),4.);
	float height=smoothstep(.04,.66,pos.y);
	bool glass=COLOR.r<.05 && COLOR.b>.1;
	bool rubber=COLOR.r<.05 && !glass;
	bool body=COLOR.r>.73;
	// Project a strip of the actual advertising atlas across the clearcoat.
	// Keep the virtual shop windows at a finite distance as the camera moves.
	vec3 world=(MODEL_MATRIX*vec4(pos,1.)).xyz;
	vec2 ray=vec2(atan(r.z,r.x)*.637+dot(world.xz,vec2(.022,.014)),r.y+.025*pos.y);
	vec3 shops=textureLod(district,vec2(ray.x,.58-ray.y*.91),glass?3.7:4.4).rgb;
	vec2 panes=fract(ray*vec2(27.,17.));
	float lights=smoothstep(.12,.22,panes.x)*(1.-smoothstep(.31,.41,panes.y));
	float sky=smoothstep(.12,.96,r.y);
	float line=exp(-abs(ray.y-.42-.11*sin(5.*ray.x))*68.);
	vec3 neon=mix(vec3(.015,.42,.71),vec3(.99,.06,.034),smoothstep(-.35,.35,r.x));
	vec3 env=mix(shops*.31,vec3(.048,.098,.172)+lights*vec3(.084,.092,.103),sky);
	env+=neon*(.58*line+.14*rim+.031)+vec3(.72,.79,.96)*exp(-abs(r.y-.068)*114.);
	env*=.18+.82*smoothstep(-.66,.08,r.y);
	vec3 paint=body?enamel.rgb:COLOR.rgb*.49;
	float shade=.111+.34*max(0.,n.y)+.092*max(0.,dot(n,normalize(vec3(-.6,.33,.32))));
	vec3 c=paint*shade*(.69+neon*.54)+env*(rubber?.032:(glass?.142:.129)+rim*.46);
	if(glass){
		c+=vec3(.002,.007,.012);
		// Dark frit follows the curved windscreen edge.
		float seal=abs(pos.z)-.64+.31*(pos.y-1.19)+.2*max(0.,abs(pos.x-.33)-.64);
		float edge=abs(seal)-.023;
		c*=.18+.82*smoothstep(.0,.017,edge);
		float pillar=abs(pos.x-.39+.27*(pos.y-.89));
		if(abs(pos.z)>.6) c*=.14+.86*smoothstep(.044,.053,pillar);
	}
	if(body && abs(pos.z)>.89 && abs(pos.x)<1.17){
		float seam=min(abs(pos.x+.906-.146*pos.y),abs(pos.x-.72+.18*pos.y));
		c*=.15+.85*smoothstep(.004,.008+fwidth(pos.x),seam);
	}
	if(pos.y<.21 && n.y<-.31){
		c+=vec3(.029,.049,.078)*(.17+COLOR.r)*(.84+.53*cos(7.*pos.x));
	}
	c*=.43+.57*height;
	ALBEDO=COLOR.a<.5?COLOR.rgb*2.35:c;
}
