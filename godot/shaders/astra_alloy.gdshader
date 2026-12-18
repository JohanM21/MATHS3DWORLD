shader_type spatial;
// Use local metres so the finish stays attached to the lifting aircraft.
varying vec3 p;
varying vec3 n;
uniform vec3 paint : source_color;
uniform bool hull;
float hash(vec2 v){
 vec3 q=fract(vec3(v.xyx)*vec3(.1031,.103,.0973));
 q+=dot(q,q.yzx+33.33);
 return fract((q.x+q.y)*q.z);
}
void vertex(){p=VERTEX;n=NORMAL;}
void fragment(){
 vec3 a=abs(n);
 vec2 uv=a.y>max(a.z,a.x)?p.xz:(a.x>a.z?p.zy:p.xy);
 vec2 cell=uv*(hull?vec2(.73,1.3):vec2(.8,1.6));
 vec2 f=.5-abs(fract(cell)-.5);
 float d=min(f.x,f.y);
 float aa=max(fwidth(d),.001);
 float joint=1.-smoothstep(.002,.003+aa,d);
 float bevel=smoothstep(.002,.006+aa,d)*(1.-smoothstep(.007,.009+aa,d));
 float rivet=1.-smoothstep(.009,.013+aa,length(f-vec2(.034,.051)));
 // Subpixel rivets merge into the finish at apron viewing distances.
 float detail=1.-smoothstep(.012,.105,max(fwidth(cell.x),fwidth(cell.y)));
 joint*=.4+.6*detail;
 rivet*=detail;
 bevel*=detail;
 float g=hash(floor(cell));
 float satin=hash(floor(uv*vec2(4.,520.)));
 float facing=clamp(dot(NORMAL,VIEW),0.,1.);
 float rim=pow(1.-facing,3.);
 float ao=hull?1.:smoothstep(-.4,1.5,p.y)*.67+.33;
 vec3 tint=paint*(.76+g*.28+satin*.065)*(1.-joint*.65-rivet*.53);
 ALBEDO=tint*ao;
 METALLIC=.37;
 ROUGHNESS=.29+.13*g+.05*satin;
 // Reflected strips from the window and overhead light wells.
 vec3 r=reflect(-VIEW,NORMAL);
 float band=pow(max(0.,1.-abs(r.y-.42)*2.),6.);
 vec3 sky=mix(vec3(.067,.12,.17),vec3(.43,.5,.61),band);
 EMISSION=ao*(sky*(.08+rim*.36+.17*bevel)+tint*.16);
 if (!hull){
  float accent=exp(-abs(p.z-14.)*.65)*exp(-abs(p.y-4.)*.39);
  EMISSION+=vec3(.17,.057,.006)*accent*(.4+rim);
  // Soft local spill along the roof coffers and lower wall lighting.
  float roof=smoothstep(8.,11.,p.y);
  float recess=exp(-abs(abs(p.x)-30.4)*1.3);
  vec3 wing=mix(vec3(.006,.8,.29),vec3(1.,.009,.193),smoothstep(-2.,2.,p.x));
  float cove=exp(-abs(mod(abs(p.x),8.)-4.)*.83);
  EMISSION+=wing*roof*(.034+.183*cove)*(.33+.67*abs(n.y));
  EMISSION+=wing*.38*recess*exp(-abs(p.y-.34)*2.);
  EMISSION+=wing*.145*exp(-abs(p.z-13.6)*.75)*exp(-abs(p.y-4.)*.37);
  EMISSION+=wing*.07*exp(-abs(p.z-14.8))*rim;
  EMISSION+=vec3(.19,.064,.012)*recess*exp(-abs(p.y-9.46)*1.7);
 }
}
