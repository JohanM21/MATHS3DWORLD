shader_type spatial;
uniform sampler2D reflection_tex : filter_linear;
uniform mat4 reflection_vp;
uniform float destination = 100.;
uniform float start_x;
varying vec3 world;
void vertex(){world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
float stripe(float d,float w){return 1.-smoothstep(w,w+max(fwidth(d),.001),abs(d));}
void fragment(){
 vec2 p=world.xz-MODEL_MATRIX[3].xz;
 vec2 tile=abs(fract(p/vec2(2.,1.))*2.-1.);
 float seam=stripe(1.-max(tile.x,tile.y),.004);
 float grain=fract(52.982*fract(dot(floor(p*220.),vec2(.06711,.00583))));
 vec4 clip=reflection_vp*vec4(world,1.);
 vec2 uv=clip.xy/max(.001,clip.w)*vec2(.5,-.5)+.5;
 float wear=.5+.24*sin(p.x*3.1+sin(p.y*2.7))+.22*sin(p.y*7.+sin(p.x*8.));
 float blur=.003+.005*grain+.006*wear;
 vec3 r=texture(reflection_tex,uv).rgb*.4;
 for(int i=1;i<=2;i++){
 vec2 o=vec2(0.,blur*float(i));
 r+=.15*(texture(reflection_tex,uv+o).rgb+texture(reflection_tex,uv-o).rgb);
 }
 float x=abs(p.x);
 float edge=stripe(x-3.,.025)+stripe(x-3.18,.009);
 float path=stripe(mod(p.x,10.)-5.,.04)*step(9.,p.y);
 float ticks=stripe(x-3.38,.095)*step(.76,fract(p.y*3.+x));
 float inset=stripe(x-3.39,.51);
 float vent=stripe(x-3.71,.105)*step(.45,fract(p.y*12.));
 vec3 wing=mix(vec3(.012,1.,.32),vec3(1.,.012,.23),smoothstep(-2.,2.,p.x));
 vec3 base=mix(vec3(.019,.023,.032),vec3(.04,.043,.049),step(x,3.));
 base*=1.-.52*inset-.34*vent;
 base*=.91+wear*.13;
 // Flush access panels, slotted drainage at the window and inset desk rings.
 float inlet=stripe(p.y+14.43,.2);
 float slots=step(.42,fract(p.x*8.));
 float radius=length(vec2(x-29.,p.y));
 float trim=stripe(radius-2.85,.022)+stripe(radius-3.04,.012);
 float panel=stripe(max(tile.x,tile.y)-.94,.004)*step(4.,x);
 float screws=stripe(length((tile-.855)*vec2(1.,.5)),.017);
 base*=1.-.4*panel-.62*screws-.76*inlet*slots;
 ALBEDO=(base+grain*.009)*(1.-seam*.85);
 ROUGHNESS=.42+wear*.19;
 EMISSION=r*(.076+.23*pow(1.-max(0.,dot(NORMAL,VIEW)),2.))*(1.-seam*.8)*(1.-.54*inset)+vec3(1.,.34,.056)*(edge+path+ticks*.58);
 // Light spill from the readers, projector canopies and panoramic glass.
 vec2 gate=vec2(mod(x,10.)-5.,p.y-14.);
 vec2 desk=vec2(x-29.,p.y);
 float apron=exp(-abs(p.y+15.)*.5);
 vec3 wash=mix(wing,vec3(.19,.084,.89),.37+.31*sin(p.x*.39))*apron*.32;
 wash+=wing*.29*(exp(-dot(gate,gate)*.25)+exp(-dot(desk,desk)*.098));
 vec2 directory=vec2(x-5.45,p.y);
 wash+=wing*.25*exp(-dot(directory,directory)*.36);
 wash+=wing*.057*exp(-abs(x-10.)*.18)*(.52+.48*cos(p.y*.82));
 // Dashes travel toward the door readers. Leave blue for the active itinerary.
 float runway=mod(x,10.)-5.;
 float dash=step(.24,fract(p.y*1.65-TIME*.71));
 float entry=stripe(abs(runway)-1.21,.028)*step(9.4,p.y)*dash;
 float halo=stripe(length(directory)-1.66,.018)*step(.25,fract(atan(p.y,directory.x+.0001)*3.82));
 EMISSION+=wing*(entry+halo*.73);
 EMISSION+=wash*(1.-seam)*(.6+wear*.4);
 EMISSION+=wing*(trim+stripe(p.y+14.18,.014));
 // Lead passengers along the cross aisle before turning through the reader pair.
 if(abs(destination)<30.){
  float x1=clamp(p.x,min(start_x,destination),max(start_x,destination));
  float horizontal=length(p-vec2(x1,7.));
  float vertical=length(p-vec2(destination,clamp(p.y,7.,14.)));
  float lead=length(p-vec2(start_x,clamp(p.y,1.,7.)));
  float track=min(min(horizontal,vertical),lead);
  float along=abs(x1-start_x)+(vertical<horizontal?p.y-7.:min(p.y-7.,0.));
  float blink=fract(along*.56-TIME*.95);
  EMISSION+=vec3(.018,1.15,2.8)*(1.-smoothstep(.092,.15,track))*(.33+.67*step(.29,blink));
 }
}

