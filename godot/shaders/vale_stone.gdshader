shader_type spatial;
render_mode diffuse_burley;
#include "res://shaders/vale_wind.gdshaderinc"
#include "res://shaders/vale_reveal.gdshaderinc"
global uniform float vale_night; // 0 day, 1 night (vale_enchantment.gd)
global uniform float vale_dusk;
uniform sampler2D pigment : filter_linear_mipmap,repeat_enable;
uniform sampler2D masonry : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D oak : filter_linear_mipmap,repeat_enable;
uniform sampler2D granite : filter_linear_mipmap,repeat_enable;
uniform sampler2D slate : filter_linear_mipmap,repeat_enable;
uniform vec3 roof : source_color;
uniform vec3 banner : source_color;
varying vec3 wp;
varying vec3 wn;
varying vec3 local;
varying flat float kind;
varying float tint;
void vertex() {
    kind=round(UV.x);
    wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    wn=MODEL_NORMAL_MATRIX*NORMAL;
    local=VERTEX;
    tint=fract(dot(MODEL_MATRIX[3].xz,vec2(.2913,.718)));
    if (kind==3.) {
        float wind=breeze(wp.xz,TIME);
        float free_end=smoothstep(.04,2.,abs(VERTEX.x));
        VERTEX.z+=free_end*(.19+.23*wind)*sin(-VERTEX.x*2.7+TIME*4.33+wp.y*.54);
        VERTEX.y+=free_end*.114*sin(VERTEX.x*2.5-TIME*3.1);
    }
    if (kind==16.) {
        VERTEX.x+=.105*abs(local.x)*sin(2.42*TIME+wp.y*.59+wp.z*.82);
    }
    // POP-IN: each batched prop settles in/out on its own distance (vale_reveal).
    VERTEX*=reveal_amount(MODEL_MATRIX[3].xyz);
}
void fragment() {
    vec3 n=normalize(wn);
    bool top=abs(n.y)>.78;
    bool side=abs(n.x)>abs(n.z);
    vec2 p=top ? wp.xz : vec2(side ? wp.z:wp.x,wp.y);
    vec2 along=top ? vec2(1.,0.) : (side ? vec2(0.,1.) : vec2(1.,0.));
    vec3 u=vec3(along.x,0.,along.y);
    vec3 v=top ? vec3(0.,0.,1.) : vec3(0.,1.,0.);
    vec3 grain=texture(pigment,p*.048).rgb;
    vec3 col=COLOR.rgb;
    float d=distance(wp,CAMERA_POSITION_WORLD);
    float base=smoothstep(-.3,3.8,local.y+.75*grain.r);
    float ao=clamp(COLOR.a,.29,1.);
    float gloss=.86;
    float strength=.22;
    vec4 stone=texture(masonry,p/5.4);
    vec4 finish=stone;
    if (kind==1.) {
        // Shingles run parallel to the eaves. Patina and glaze vary by roof.
        finish=texture(slate,p*vec2(.23,.35));
        col=mix(roof,vec3(.095,.119,.132),.075+.27*tint);
        col*=vec3(1.05,.97,.86)+.24*finish.a;
        gloss=.55;
        strength=.51;
    } else if (kind==2.) {
        col*=mix(vec3(.79,.82,.82),vec3(1.09,.99,.88),stone.a);
        col*=mix(.50,1.,base)*(.76+.37*grain.b);
        // Water stains creep up the bridge piers in the gaps between blocks.
        float damp=1.-smoothstep(.12,1.95,wp.y+.66*(grain.g-.5)+.4*stone.r);
        col*=mix(vec3(1.),vec3(.25,.36,.33),damp);
        gloss-=.42*damp;
        if (top && abs(wp.x-64.)<5.32 && wp.z>40. && wp.z<184.1) {
            col*=mix(vec3(1.,1.02,1.08),vec3(1.43,1.45,1.5),smoothstep(3.7,4.21,abs(wp.x-64.)));
            // Each 18 m span carries a lamp at either side of its last pier.
            vec2 gap=vec2(abs(wp.x-64.)-5.43,mod(wp.z-49.,18.)-9.);
            float pool=max(0.,1.-dot(gap,gap)/39.);
            EMISSION=col*vec3(.69,.33,.11)*pool*pool*(vale_night+.28*vale_dusk);
        }
        strength=.54;
    } else if (kind==3.) {
        col=banner;
        gloss=.74;
        strength=.04;
    } else if (kind==6.) {
        finish=texture(granite,p*.31);
        float moss=smoothstep(.53,.87,n.y*.59+finish.a*.55+grain.r*.52-.19);
        col=mix(col*mix(vec3(.64,.74,.9),vec3(1.1,.96,.78),grain.b),vec3(.093,.112,.031),moss);
        col*=.55+.67*base+.31*grain.g;
        strength=.96;
    } else if (kind==9.) {
        finish=texture(oak,vec2(p.x*.62,p.y*.19));
        col*=.69+.45*grain.b;
        strength=.39;
    } else if (kind==10.) {
        METALLIC=.61;
        gloss=.27+.18*grain.r;
        col=mix(col,vec3(.061,.119,.105),smoothstep(.59,.87,grain.r)*.79);
    } else if (kind==11.) {
        gloss=.19;
        // Narrow diamond leads on tall lights.
        vec2 lead=abs(fract(vec2(p.x+.6*p.y,p.x-.6*p.y)*3.1)-.5);
        col=mix(col,vec3(.109,.192,.233),.29+.24*grain.b);
        col*=1.-.52*smoothstep(.455,.49,max(lead.x,lead.y))*(1.-smoothstep(10.,48.,d));
        strength=.03;
        // Candlelight behind most of the glass once the sun is down.
        float home=fract(sin(dot(floor(wp/vec3(4.,5.,4.)),vec3(12.9,78.2,37.7)))*4375.5);
        EMISSION=vec3(1.45,.68,.21)*vale_night*step(.24,home)*(.6+.75*home)*(1.-.6*smoothstep(.455,.49,max(lead.x,lead.y)));
    } else if (kind==5.) {
        EMISSION=col*(.41+2.6*vale_night);
        gloss=.38;
    } else if (kind==16. || kind==17. || kind==18.) {
        col*=.78+.28*grain.r;
        if (kind==17.) {
            // Stained lime plaster near the plinth and along the stud work.
            vec3 wash=texture(pigment,p*vec2(.132,.043)).rgb;
            col*=mix(.46,.93,smoothstep(.31,2.4,local.y+wash.b*.63))*(.81+.32*wash.r);
            col*=mix(vec3(.96,.82,.66),vec3(.91,.982,1.),tint);
        }
        if (kind==18.) col=mix(col,banner,step(col.g,.12)*.77);
        finish=vec4(.59,.5,.5,.5);
    }
    float relief=1.-smoothstep(52.,165.,d);
    vec2 lateral=(finish.gb*2.-1.)*strength*relief;
    NORMAL=normalize(mat3(VIEW_MATRIX)*(n+u*lateral.x+v*lateral.y));
    col*=mix(.99,.33+finish.r*1.1,kind==0. || kind==10. ? .38:1.);
    ALBEDO=col*ao;
    ROUGHNESS=gloss;
}
