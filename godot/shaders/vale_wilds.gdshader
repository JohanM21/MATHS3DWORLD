shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "res://shaders/vale_reveal.gdshaderinc"
uniform sampler2D granite : filter_linear_mipmap,repeat_enable;
uniform sampler2D pigment : filter_linear_mipmap,repeat_enable;
varying vec3 world;
varying flat float kind;
varying vec2 cloth;

void vertex(){
    world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    kind=UV.x;
    if(kind==3.) VERTEX.x+=UV.y*UV.y*.27*sin(TIME*1.6+world.z*.8+world.x*.6);
    cloth=vec2((abs(VERTEX.x)-5.015)/1.51,UV.y-.5);
    if(kind==4. || kind>=7.) VERTEX.z+=UV.y*(.34*sin(TIME*2.1+world.x*.96+world.y)+.08*sin(world.x*8.+TIME*4.));
    // POP-IN: each flower, lily or rock grows in on its own distance (vale_reveal).
    VERTEX*=reveal_amount(MODEL_MATRIX[3].xyz);
}
void fragment(){
    if(!FRONT_FACING) NORMAL=-NORMAL;
    vec3 n=mat3(INV_VIEW_MATRIX)*NORMAL;
    vec2 p=abs(n.y)>.73?world.xz:vec2(abs(n.z)>abs(n.x)?world.x:world.z,world.y);
    vec4 stone=texture(granite,p*.087);
    vec3 grain=texture(pigment,p*.012).rgb;
    vec3 col=COLOR.rgb;
    ROUGHNESS=.84;
    if(kind==1.){
        // Reflect the sky on alternate cut faces. Bands of light rise through the core.
        float edge=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
        float vein=pow(.5+.5*sin(world.y*.93+grain.b*4.-TIME*1.2),9.);
        // Inclusions lie behind the cut surface and shift with the view angle.
        vec3 inner=texture(pigment,p*.066+VIEW.xy*.034+grain.rb*.08).rgb;
        float fracture=1.-smoothstep(.004,.033,abs(inner.b+.14*inner.r-.51));
        float glint=pow(max(0.,dot(reflect(-VIEW,NORMAL),normalize(vec3(.4,.83,.31)))),22.);
        col*=.52+.71*inner.b+.36*stone.r;
        col+=vec3(.23,.44,.54)*fracture*(.19+edge)+glint*.54;
        float facet=clamp(.6+n.x*.27+n.z*.38,.1,1.);
        col=mix(col,vec3(.76,.97,1.),.28*edge+.36*smoothstep(.71,1.,UV.y));
        EMISSION=col*(.18+facet*.61+vein*.34+edge*.94)*(.22+UV.y);
        col*=.32+.54*UV.y;
        ROUGHNESS=.14;
        METALLIC=.28;
    }else if(kind>=7.){
        vec2 q=cloth*vec2(1.,2.15);
        float radius=length(q);
        float angle=atan(q.y,q.x+.00001);
        float petal=cos(angle*(kind-2.));
        float border=max(abs(cloth.x),abs(cloth.y));
        float seam=min(abs(border-.442),abs(border-.475));
        float motif=min(abs(radius-.313),abs(radius-.188-.077*petal));
        motif=min(motif,abs(abs(q.x)+abs(q.y)*.52-.36));
        float thread=1.-smoothstep(.007,.013+fwidth(radius)*.6,min(seam,motif));
        thread=max(thread,1.-smoothstep(.044,.067,radius));
        col=mix(col*.62,vec3(.97,.63,.184),thread);
        col*=.83+.16*cos(cloth.x*25.+cloth.y*2.+TIME)+.14*stone.r;
        EMISSION=col*(.09+.18*thread);
        ROUGHNESS=.72-.36*thread;
    }else if(kind==6.){
        // Thin-hot joints between cooled layers of basalt.
        float crack=abs(sin(world.y*.69+grain.r*4.8+stone.r*.24));
        EMISSION=vec3(2.4,.31,.028)*(1.-smoothstep(.006,.061,crack))*smoothstep(.39,.73,grain.b);
        col*=.27+.79*stone.r+.38*grain.r;
        NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(stone.g-.5,0.,stone.b-.5)*.49);
    }else if(kind==5.){
        EMISSION=col*3.4;
    }else if(kind==4.){
        col*=.82+.31*stone.r;
        EMISSION=col*.15;
    }else if(kind==2.){
        METALLIC=.69;
        ROUGHNESS=.29;
        EMISSION=col*.35;
    }else if(kind==3.){
        col*=.67+grain.b*.6;
        EMISSION=col*.14;
    }else{
        float band=sin(world.y*1.56+grain.b*6.+stone.a*.7);
        col*=clamp(.09+stone.r*.87+grain.g*.64+.12*band,.28,1.42);
        NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(stone.g-.5,0.,stone.b-.5)*.51);
    }
    ALBEDO=col;
}
