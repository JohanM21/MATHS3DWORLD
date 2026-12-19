shader_type spatial;
render_mode diffuse_lambert, cull_disabled, specular_disabled;
#include "res://shaders/vale_map.gdshaderinc"
uniform bool plants;
varying vec3 color;
varying float luminous;
void vertex(){
    vec2 eye=CAMERA_POSITION_WORLD.xz;
    vec2 offset=mod(INSTANCE_CUSTOM.xy*60.-eye+30.,60.)-30.;
    vec2 p=eye+offset;
    vec4 ground=field(p);
    vec4 area=regions(p);
    float h=elevation(ground);
    float r=INSTANCE_CUSTOM.z;
    float a=INSTANCE_CUSTOM.w*TAU;
    mat2 rotation=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
    vec3 patch=textureLod(pigment,p*.009,0.).rgb;
    float bank=(1.-smoothstep(.85,3.8,h))*smoothstep(-.26,.42,h);
    float size=(1.-smoothstep(20.,29.,length(offset)))*(1.-city(p))*smoothstep(-.45,.02,h);
    float ice=area.w*step(p.y,0.);
    if(area.z>0. && marsh_floor(p,h)) size=0.;
    vec3 v=VERTEX;
    luminous=0.;
    if(plants){
        float meadow=1.-smoothstep(112.,163.,h);
        float grove=smoothstep(.57,.76,patch.r+.14*r);
        size*=max(bank,grove*meadow)*(1.-smoothstep(.19,.62,ground.b))*(1.-ice);
        size*=mix(.34,.92,r)*(1.-.91*area.y)*(1.+1.88*bank);
        v.xz*=.66+.43*INSTANCE_CUSTOM.w;
        color=mix(vec3(.095,.186,.035),vec3(.53,.44,.113),patch.b);
        color=mix(color,vec3(.34,.202,.048),area.x);
        color=mix(color,vec3(.038,.207,.097),bank);
        color=mix(color,vec3(.21,.036,.049),area.y);
        color=mix(color,vec3(.064,.386,.524),area.z);
        color*=(.19+.93*UV.y)*(.63+.44*r);
        luminous=area.z*UV.y*UV.y*.84;
        v.x+=.12*UV.y*UV.y*sin(TIME*1.72+p.x*.39+p.y*.23);
        NORMAL=vec3(0.,1.,0.);
    }else{
        float shoulder=1.-smoothstep(.13,.56,abs(ground.b-.39));
        size*=.16+pow(r,4.)*(.33+1.14*shoulder+1.21*bank+1.34*area.y+.69*area.z);
        size*=1.-.79*smoothstep(.57,.98,ground.b);
        v.z*=.37+.69*patch.g;
        v.y*=.54+.44*INSTANCE_CUSTOM.w;
        v.x+=v.y*.65*sin(17.*a);
        NORMAL.xz=rotation*NORMAL.xz;
        color=mix(vec3(.112,.091,.069),vec3(.295,.249,.193),patch.g);
        color=mix(color,vec3(.42,.185,.066),area.x);
        color=mix(color,vec3(.044,.029,.035),area.y);
        color=mix(color,vec3(.135,.102,.219),area.z);
        color=mix(color,vec3(.38,.47,.56),ice);
        color*=(.61+.62*INSTANCE_CUSTOM.w)*(.54+UV.y*.69);
        luminous=area.z*.16;
    }
    color*=ground.a;
    v.xz=rotation*v.xz;
    VERTEX=vec3(p.x,h-.009,p.y)+v*size;
}
void fragment(){
    ALBEDO=color;
    EMISSION=color*luminous;
}
