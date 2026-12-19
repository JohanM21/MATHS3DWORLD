shader_type spatial;
render_mode unshaded, cull_disabled;
instance uniform float phase;
varying vec3 local;
varying float height;
varying float hot;
varying float part;

float radius_at(float y){
	return .46+.07*cos(y*6.)-.12*sin(y*2.7);
}

void vertex(){
	// The rotary deposition head follows the ribbed shell's current perimeter.
	float cycle=fract(TIME/17.+phase);
	height=1.48*min(1.,cycle*1.17);
	float angle=cycle*125.6637;
	part=COLOR.r;
	hot=0.;
	if(part>.2){
		hot=1.-smoothstep(.85,.89,cycle);
		float lift=height+.12*(1.-hot);
		VERTEX.y+=lift;
		if(part<.94){
			VERTEX.x+=radius_at(height)*cos(angle);
			if(part<.8) VERTEX.z+=radius_at(height)*sin(angle);
		}
	}else{
		VERTEX.xz*=radius_at(VERTEX.y);
	}
	local=VERTEX;
}
void fragment(){
	vec3 n=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
	vec3 r=reflect(-normalize(CAMERA_POSITION_WORLD-(MODEL_MATRIX*vec4(local,1.)).xyz),n);
	float shine=pow(abs(r.y),9.)+.52*pow(abs(r.x),21.);
	vec3 c=vec3(.055,.094,.12)+vec3(.64,.82,.92)*shine;
	if(part<.2){
		if(local.y>height) discard;
		float a=atan(local.z,local.x+.00001)*2.864789;
		vec2 web=abs(fract(a+vec2(-1.,1.)*local.y*4.)-.5);
		if(min(web.x,web.y)>.115 && local.y>.085 && local.y<1.38) discard;
		c*=.68+.32*cos(local.y*296.);
		c+=vec3(3.,.43,.026)*exp(-29.*abs(height-local.y));
	}else if(part<.4){
		c=vec3(5.,1.4,.15)*hot;
	}else if(part<.6){
		c*=vec3(1.,.51,.074);
	}
	ALBEDO=c;
}
