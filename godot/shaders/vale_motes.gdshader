shader_type spatial;
// Small camera-facing lights. mode 0: pollen by day and fireflies by night around
// the player, 1: butterflies, 2: paper lanterns over the lake, 3: petals of Aeterna.
// Positions are computed in world space, so the nodes stay at the origin and
// `origin` carries the tree's position.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://shaders/vale_map.gdshaderinc"
uniform int mode = 0;
uniform vec3 origin;
global uniform float vale_night;
varying vec4 tint;
void vertex() {
    vec4 s=INSTANCE_CUSTOM;
    float t=TIME;
    vec3 at;
    float size=.05;
    tint=vec4(1.);
    if(mode<=1) {
        // Fixed world samples wrapped around the camera, riding on the terrain.
        float tile=mode==0 ? 46. : 58.;
        vec2 eye=CAMERA_POSITION_WORLD.xz;
        vec2 home=s.xy*tile;
        if(mode==0) home+=vec2(sin(t*.31+s.z*40.),cos(t*.27+s.w*40.))*1.5;
        else home+=vec2(sin(t*.5+s.z*40.)+.5*sin(t*1.7+s.w*9.),cos(t*.43+s.w*40.)+.5*cos(t*1.9))*2.4;
        vec2 off=mod(home-eye+tile*.5,tile)-tile*.5;
        vec2 p=eye+off;
        float h=max(elevation(field(p)),0.);
        float d=length(off);
        float edge=(1.-smoothstep(tile*.34,tile*.49,d))*smoothstep(.8,2.4,d);
        if(mode==0) {
            at=vec3(p.x,h+.35+2.9*s.z+.4*sin(t*.7+s.w*50.),p.y);
            float blink=pow(.5+.5*sin(t*(1.1+s.z)+s.w*90.),3.);
            vec3 fly=mix(vec3(1.7,2.1,.42),vec3(.42,1.9,2.2),step(.68,s.w));
            tint=mix(vec4(1.25,1.08,.72,.42),vec4(fly*1.5,blink),vale_night);
            size=mix(.022,.071,vale_night)*(.6+.8*s.w);
            size*=smoothstep(1.7,4.6,distance(at,CAMERA_POSITION_WORLD));
        } else {
            at=vec3(p.x,h+.7+1.5*s.z+.35*sin(t*1.9+s.w*50.),p.y);
            tint.rgb=mix(mix(vec3(.22,.55,1.2),vec3(1.25,.52,.16),step(.4,s.w)),vec3(1.1,.93,1.2),step(.75,s.w));
            // Snow and ash are no place for butterflies, and they sleep at night.
            vec4 zone=regions(p);
            edge*=(1.-zone.y)*(1.-zone.w*step(p.y,0.))*step(vale_night,.6);
            size=.1;
        }
        size*=edge;
    } else if(mode==2) {
        float life=fract(s.w+t*.0052);
        vec2 home=vec2(mix(-560.,560.,s.x),mix(-10.,190.,s.y));
        at=vec3(home.x+life*70.+7.*sin(t*.12+s.z*30.),3.+life*(150.+130.*s.z),home.y+9.*sin(t*.09+s.w*30.));
        size=1.7*smoothstep(0.,.05,life)*(1.-smoothstep(.78,1.,life))*vale_night;
        float flicker=.86+.14*sin(t*5.+s.z*70.);
        tint=vec4(mix(vec3(3.1,1.18,.29),vec3(2.8,1.6,.62),s.z)*flicker,1.);
    } else {
        float life=fract(s.w+t*(.011+.008*s.z));
        float a=s.x*TAU+life*3.2;
        float r=125.*sqrt(s.y)+life*22.;
        at=origin+vec3(cos(a)*r,175.*(1.-life)+2.,sin(a)*r);
        at.xz+=vec2(sin(t*.8+s.z*60.),cos(t*.7+s.w*60.))*3.;
        size=(.42+.5*s.z)*smoothstep(0.,.06,life)*(1.-smoothstep(.94,1.,life));
        tint=vec4(mix(vec3(.72,.60,1.),vec3(1.,.66,.80),s.z)*mix(.95,1.7,vale_night),.92);
    }
    if(size<=.0001) {
        VERTEX=vec3(0.);
    } else if(mode==1) {
        // Two hinged wings and a heading that follows the drift.
        float a=s.w*TAU+t*.6*sin(s.z*9.);
        float beat=abs(sin(t*(9.+4.*s.z)))*1.25;
        vec3 v=vec3(VERTEX.x*cos(beat),abs(VERTEX.x)*sin(beat),VERTEX.y)*size*2.;
        v.xz=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)))*v.xz;
        VERTEX=at+v;
    } else {
        vec2 v=VERTEX.xy;
        if(mode==3) {
            float a=t*(.6+s.z)+s.w*30.;
            v=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)))*v;
            v.x*=.45+.5*abs(sin(a*.8));
        }
        VERTEX=at+mat3(INV_VIEW_MATRIX)*vec3(v*size*2.,0.);
    }
}
void fragment() {
    vec2 q=(UV-.5)*2.;
    float a;
    vec3 col=tint.rgb;
    if(mode==1) {
        // Upper and lower wing, with a dark margin.
        vec2 w=vec2(abs(q.x),q.y);
        float upper=length((w-vec2(.5,-.32))*vec2(1.,1.25))-.47;
        float lower=length((w-vec2(.36,.36))*vec2(1.2,1.))-.36;
        float d=min(upper,lower);
        a=1.-smoothstep(-.02,.02,d);
        col*=mix(1.,.12,smoothstep(-.13,-.07,d));
    } else if(mode==2) {
        // A tapered paper shade, a flame at its mouth and a warm halo.
        vec2 l=vec2(q.x,q.y)*2.4;
        float shade=(1.-smoothstep(.0,.09,abs(l.x)-.52+.11*l.y))*(1.-smoothstep(.66,.74,abs(l.y)));
        col*=mix(.42,1.25,smoothstep(-.8,.7,l.y));
        float halo=.23*exp(-3.2*length(q))*(1.-smoothstep(.7,1.,length(q)));
        a=max(shade,halo);
    } else if(mode==3) {
        a=1.-smoothstep(.50,.56,length(vec2(q.x*1.5,q.y))+.18*q.y);
    } else {
        float r=length(q);
        a=exp(-r*4.2)*(1.-smoothstep(.75,1.,r))*2.2;
    }
    ALBEDO=col;
    ALPHA=clamp(a*tint.a,0.,1.);
}
