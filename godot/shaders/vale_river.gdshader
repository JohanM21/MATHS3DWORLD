shader_type spatial;
render_mode unshaded;
#include "res://shaders/vale_map.gdshaderinc"
global uniform float vale_night; // vale_enchantment.gd
global uniform float vale_dusk;
global uniform vec3 vale_sun;
uniform sampler2D reflection_tex : filter_linear,repeat_disable;
uniform mat4 reflection_vp;
uniform float mirror_live=1.; // 0 = high above the lake, mirror paused (sunvale.gd)
uniform vec3 calm_sky : source_color;
uniform vec4 footfalls[5];
uniform vec4 moorings[4];
uniform vec3 span;
uniform vec2 outlets;
varying vec3 wp;
void vertex() { wp=VERTEX; }

void fragment() {
    vec2 p=wp.xz;
    float depth=max(.0,-elevation(field(p)));
    vec3 eye=CAMERA_POSITION_WORLD-wp;
    float d=length(eye);
    vec3 view=normalize(eye);
    float t=TIME;
    // Two crossing wind-driven wave trains and fine capillary ripples.
    vec3 wave=texture(pigment,p*vec2(.006,.021)-vec2(.003,.008)*t).rgb;
    vec3 chop=texture(pigment,vec2(p.x+p.y,p.y-p.x)*vec2(.014,.036)+vec2(.005,-.014)*t).rgb;
    vec3 small=texture(pigment,p*.091-t*vec2(.036,-.018)).rgb;
    vec2 ripple=(wave.rg-.5)*.24+(chop.br-.5)*.16+(small.gr-.5)*.13;
    ripple+=.013*sin(p.xy*vec2(1.12,2.13)+vec2(-1.7,2.1)*t+wave.b*3.);
    if (d<19.) {
        for(int i=0;i<5;i++){
            vec4 step_at=footfalls[i];
            vec2 diff=p-step_at.xy;
            float radius=length(diff);
            float ring=radius-step_at.z*1.12;
            float fade=(1.-smoothstep(.3,2.65,step_at.z))*step_at.w;
            ripple+=diff/max(.01,radius)*sin(32.*ring)*exp(-17.*ring*ring)*.13*fade;
        }
    }
    vec3 normal=normalize(vec3(ripple.x,1.,ripple.y));
    vec3 ray=reflect(-view,normal);
    float fresnel=.044+.88*pow(1.-clamp(dot(view,normal),0.,1.),4.4);
    vec4 clip=reflection_vp*vec4(wp,1.);
    vec2 uv=clip.xy/max(.001,clip.w)*vec2(.5,-.5)+.5;
    vec2 offset=ripple*vec2(.11,.35)/(1.+d*.003);
    vec3 image=texture(reflection_tex,clamp(uv+offset,.002,.998)).rgb;
    // At altitude let reflected clouds and their shade break up the open water.
    vec2 drift=vec2(.00062,.00027)*t;
    float bank=texture(pigment,p*.00094-drift).b;
    float cloud=texture(pigment,p*.00094+.16*ray.xz/(.25+max(0.,ray.y))-drift).b;
    vec3 calm=calm_sky*mix(vec3(.29,.54,.79),vec3(1.33,1.22,1.11),smoothstep(.42,.69,cloud));
    // Above mirror range, intersect the reflected ray with the arcade plane.
    // The opening under each arch stays transparent to the sky.
    if(mirror_live<1. && abs(ray.z)>.001 && ray.y>0.) {
        float travel=(span.y-p.y)/ray.z;
        vec2 hit=vec2(p.x-span.x,0.)+ray.xy*travel;
        if(travel>0. && hit.x> -3. && hit.x<7.*span.z+3. && hit.y<39.) {
            float opening=length(vec2(mod(hit.x,span.z)-.5*span.z,max(0.,hit.y-17.)));
            calm*=1.-.56*smoothstep(12.,14.,opening);
        }
    }
    image=mix(calm,image,mirror_live);
    vec3 water=mix(vec3(.004,.023,.067),vec3(.003,.101,.148),.17+.77*wave.b);
    water=mix(vec3(.034,.359,.289),water,smoothstep(.3,6.1,depth+.72*(chop.g-.5)));
    water=mix(vec3(.28,.337,.236),water,smoothstep(.0,.83,depth));
    // A warmer, sandy bed in the oasis and blue-green shallows in the delta.
    float oasis=regions(p).x;
    float delta=smoothstep(1200.,1900.,p.x)*smoothstep(80.,660.,p.y);
    water=mix(water,vec3(.014,.224,.267)*(.74+.51*wave.b),delta*.45);
    water=mix(water,mix(vec3(.32,.33,.13),vec3(.007,.236,.214),smoothstep(.2,3.8,depth)),oasis);
    if(d<95. && depth<4.2){
        // Moving caustic threads fade below deep water and at grazing angles.
        vec2 st=p*.036+ripple*.21;
        float u=texture(pigment,st+vec2(.004,.012)*t).b;
        float v=texture(pigment,st.yx-vec2(.007,.006)*t).b;
        float line=1.-smoothstep(.003,.051,abs(u+v-1.));
        float bed=(1.-smoothstep(1.2,4.2,depth))*(1.-smoothstep(45.,95.,d));
        water+=vec3(.17,.24,.14)*line*bed*(1.-fresnel)*smoothstep(.08,.4,depth);
    }
    // The lake darkens with the sky and keeps a faint light of its own.
    water*=mix(vec3(1.),vec3(.085,.13,.29),vale_night)*mix(vec3(1.),vec3(1.05,.72,.74),vale_dusk);
    water+=vec3(.004,.05,.07)*vale_night*pow(wave.b*chop.r*2.6,3.);
    // Let deep blue and green absorption show through the reflected sky.
    water=mix(water,image*vec3(.49,.82,.96),.043+.79*pow(fresnel,1.52));
    water*=mix(vec3(1.06,1.08,1.08),vec3(.58,.68,.85),smoothstep(.45,.72,bank));
    // Small points of broken light on sunlit crests shrink in the distance.
    float glitter=smoothstep(.73,.84,small.g*.42+chop.r*.34+wave.g*.34);
    water+=vec3(.95,.88,.62)*glitter*(1.-bank)*(1.-vale_night)*(1.-smoothstep(130.,540.,d));
    float spec=pow(max(0.,dot(ray,vale_sun)),350.);
    water+=mix(vec3(1.,.88,.62),vec3(1.5,.55,.2),vale_dusk)*spec*2.4*(1.-vale_night);
    // Broad, broken path under the moon (MOON in vale_sky).
    float moonlit=max(0.,dot(ray,vec3(.4976,.4067,-.7661)));
    water+=vec3(.55,.62,.95)*(pow(moonlit,240.)*1.5+pow(moonlit,26.)*.11)*vale_night;
    float wash=depth+.23*(wave.b-.5)+.11*sin(t*1.91+wave.r*7.+depth*6.);
    float foam=(1.-smoothstep(.015,.092,abs(wash-.16)))*smoothstep(.25,.68,small.r+chop.r*.31);
    // Narrow, irregular lace where the hulls displace water.
    for (int i=0;i<4;i++) {
        vec4 boat=moorings[i];
        vec2 delta=(p-boat.xy)/max(boat.w,.1);
        if(dot(delta,delta)>230.) continue;
        vec2 axis=vec2(sin(boat.z),cos(boat.z));
        float side=abs(dot(delta,vec2(axis.y,-axis.x)));
        float hull=length(vec2(side*.54,dot(delta,axis)*.134));
        water*=1.-.39*(1.-smoothstep(.78,1.56,hull));
        foam+=.64*(1.-smoothstep(.02,.17,abs(hull-1.+.19*(wave.r-.5))))*smoothstep(.43,.64,small.g);
    }
    vec2 arcade=p-span.xy;
    if(arcade.x>-18. && arcade.x<7.*span.z+64. && abs(arcade.y)<40.) {
        float bay=mod(arcade.x+.5*span.z,span.z)-.5*span.z;
        float base=length(max(abs(vec2(bay,arcade.y))-vec2(3.8,5.),vec2(0.)));
        float pool=length(vec2(min(abs(p.x-outlets.x),abs(p.x-outlets.y))*.68,arcade.y-15.));
        float churn=1.-smoothstep(2.,9.,pool+wave.g*2.-chop.b*2.);
        float rings=sin(pool*3.1-3.7*t+chop.b*4.);
        foam+=churn*(.3+.8*small.r)+.35*smoothstep(.65,1.,rings)*(1.-smoothstep(5.,14.,pool));
        water*=1.-.61*(1.-smoothstep(0.,6.,base))*step(arcade.x,7.*span.z+8.);
        water+=vec3(.028,.22,.21)*churn;
    }
    water=mix(water,vec3(.83,.88,.79)*mix(1.,.2,vale_night),min(1.,foam*.72));
    float shadow=(1.-smoothstep(4.,8.,abs(p.x-72.+ripple.x*7.)))*(1.-smoothstep(66.,76.,abs(p.y-108.)));
    // Soften the line of contact around each bridge footing.
    vec2 pier=vec2(p.x-64.,mod(p.y-49.,18.)-9.);
    float contact=length(max(abs(pier)-vec2(1.6,5.8),vec2(0.)));
    water*=1.-.56*(1.-smoothstep(.0,2.4,contact))*step(abs(p.y-112.),68.);
    ALBEDO=water*(1.-.47*shadow);
}
