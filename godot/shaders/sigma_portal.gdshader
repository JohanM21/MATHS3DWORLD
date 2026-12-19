shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float charge;
uniform float unlock;
uniform int mode;
varying vec3 local;
varying float camera_z;
void vertex(){
	camera_z = (inverse(MODELVIEW_MATRIX)*vec4(0.,0.,0.,1.)).z;
	local=VERTEX;}
float stroke(float d,float w){
	float a=clamp(fwidth(d),.005,.09);
	return 1.-smoothstep(w,w+a,abs(d));
}
void fragment(){
	vec3 cyan=vec3(.04,1.15,1.8);
	vec3 violet=vec3(.96,.18,1.75);
	vec3 hot=mix(vec3(1.6,.52,.085),vec3(.1,1.8,.85),unlock);
	float power=.68+charge*.85;
	vec2 p=vec2(abs(local.x),local.y);
	vec3 col=vec3(.012,.018,.052);
	if(mode==0){
		// Mirrored stepped plating and signal traces on the two wings.
		float r=length(p-vec2(0.,4.));
		float bevel=p.x+.63*abs(p.y-4.5);
		float panel=fract(bevel*.29);
		col+=vec3(.085,.12,.19)*(.35+panel*.6+.22*sin(p.y*1.6));
		col*=.32+.68*smoothstep(.01,.05,panel);
		col+=vec3(.23,.29,.4)*stroke(panel-.065,.009);
		float arc=abs(r-16.85);
		col+=cyan*power*(stroke(arc,.045)+.35*exp(-5.*arc));
		col+=violet*stroke(r-16.48,.018);
		float y=p.y-3.1*clamp((p.x-8.)/3.1,0.,1.);
		float lane=floor(y/.47);
		float track=abs(mod(y,.47)-.235);
		float end=12.4+1.55*sin(lane*13.);
		float pulse=pow(.5+.5*cos(p.x*1.7+TIME*3.8+lane),6.);
		if(y>0. && y<4.7 && p.x>6. && p.x<end+.09){
			col+=mix(cyan,violet,fract(lane*.38))*power*(stroke(track,.022)*(.3+pulse)+stroke(length(vec2(p.x-end,track)),.08));
		}
		float rail=abs(p.x-5.67-max(p.y-7.,0.)*.65);
		if(p.y<9.5){
			col+=cyan*power*(stroke(rail,.065)+.38*exp(-rail*6.));
			if(p.x>6.1 && p.x<6.65 && p.y<7.){
				col+=hot*stroke(fract((p.y-p.x*.52)*2.)-.5,.24)*(.38+.9*step(p.y,unlock*7.));
			}
		}
		if(p.y>9.6 && p.x>5.6){
			col+=violet*power*stroke(p.y-10.2-max(0.,10.-p.x)*.78,.045);
		}
	}else if(mode==1){
		// Counter-rotating graduations and an unlocking progress arc.
		vec2 q=local.xy;
		float r=length(q);
		float a=atan(q.y,q.x);
		float ticks=step(.51,fract((a-TIME*.22)*11.459));
		col=cyan*(stroke(r-4.65,.045)+stroke(r-3.04,.04));
		col+=violet*stroke(r-4.35,.17)*ticks;
		col+=cyan*stroke(r-2.67,.11)*step(.18,fract((a+TIME*.5)*.955));
		col+=hot*stroke(r-2.2,.085)*step(fract(.25-a/6.283185),unlock);
		col+=cyan*stroke(abs(q.x)+abs(q.y)-1.75,.045);
		col=col*power+cyan*.28*exp(-5.*abs(r-3.));
	}else{
		// Local +Z points back across the landing. Pulses run towards the door.
		float z=local.z;
		float wave=pow(.5+.5*cos(z*2.7+TIME*5.),4.);
		float chevron=abs(mod(z-p.x*.52+1.,2.)-1.);
		col=cyan*stroke(p.x-3.7,.045)+violet*stroke(p.x-3.94,.023);
		col+=mix(cyan,hot,unlock)*stroke(chevron,.09)*(1.-smoothstep(1.2,1.35,p.x));
		col*=power*(.35+wave)*smoothstep(0.,1.,z)*(1.-smoothstep(10.,12.,z));
	}
	if(mode!=0 && max(col.r,max(col.g,col.b))<.035){discard;}
	ALBEDO=(mode==0 && camera_z < 0.) ? col*.008 : col;
}
