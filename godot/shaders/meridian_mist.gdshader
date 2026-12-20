shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
instance uniform vec4 tint;
instance uniform float phase;
instance uniform bool stack=false;
varying float distance_m;
void vertex(){
	// Turn each exhaust plume toward the camera, keeping its base on the grate.
	vec3 dir=CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz;
	distance_m=length(dir);
	vec3 right=normalize(vec3(dir.z+.00001,0.,-dir.x));
	mat4 facing=mat4(vec4(right,0.),vec4(0.,1.,0.,0.),vec4(cross(right,vec3(0.,1.,0.)),0.),MODEL_MATRIX[3]);
	MODELVIEW_MATRIX=VIEW_MATRIX*facing;
	if(stack){
		VERTEX.xy*=vec2(5.3,8.);
		VERTEX.x+=(1.-UV.y)*(1.-UV.y)*8.;
	}
}
float hash(vec2 p){
	vec3 q=fract(p.xyx*vec3(.1031,.103,.0973));
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
float noise(vec2 p){
	vec2 i=floor(p),f=smoothstep(vec2(0.),vec2(1.),fract(p));
	return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),mix(hash(i+vec2(0.,1.)),hash(i+1.),f.x),f.y);
}
void fragment(){
	if(phase<0.){
		// Local haze around sodium luminaires without a volumetric fog pass.
		vec2 q=(UV-.5)*2.;
		float shaft=exp(-abs(q.x)*2.5)*smoothstep(.0,.28,q.y);
		float halo=exp(-length(q)*5.);
		ALBEDO=tint.rgb;
		ALPHA=(halo*.44+shaft*.08)*(1.-smoothstep(.56,1.,length(q)))*(1.-smoothstep(70.,90.,distance_m));
	}else{
		float h=1.-UV.y;
		float t=TIME*.54+phase;
		float x=UV.x-.5-(stack?.058:.17)*h*sin(t+4.*h);
		vec2 uv=vec2(x*5.,h*3.-t);
		float vapor=noise(uv)*.59+noise(uv*2.7-t*.45)*.28+noise(uv*6.)*.13;
		float width=.08+.46*h;
		float wisp=1.-smoothstep(.0,width,abs(x+(vapor-.5)*.24));
		float fade=smoothstep(1.,3.,distance_m)*(1.-smoothstep(42.,63.,distance_m));
		if(stack) fade=.73*(1.-smoothstep(160.,252.,distance_m));
		ALBEDO=tint.rgb;
		ALPHA=.66*wisp*smoothstep(.22,.84,vapor)*(1.-h)*fade*smoothstep(0.,.04,h);
	}
}
