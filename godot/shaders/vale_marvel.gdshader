shader_type spatial;
// Colossal sights of the outer realms (generate_vale_marvels.py, vale_marvels.gd).
// COLOR.a picks the finish: 1 stone or bone, .7 gold, .5 crystal / ice,
// .3 thin tissue lit from behind (petals, wings, gills), 0 pure light.
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
#include "res://shaders/vale_reveal.gdshaderinc"
uniform sampler2D granite : filter_linear_mipmap,repeat_enable;
uniform sampler2D pigment : filter_linear_mipmap,repeat_enable;
uniform float grain_size = .03;   // texture repeats per metre
uniform float snow = 0.;          // powder on upward faces
uniform float glow = 1.;
uniform vec3 tint : source_color = vec3(1.); // stone and bone only
global uniform float vale_night;
varying vec3 world;
varying vec3 wn;
void vertex() {
    // Batched pieces (mushrooms) grow in on their own distance.
    VERTEX*=reveal_amount(MODEL_MATRIX[3].xyz);
    world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    wn=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment() {
    vec3 n=normalize(wn);
    if(!FRONT_FACING) { NORMAL=-NORMAL; n=-n; }
    vec3 p=world*grain_size;
    vec3 w=pow(abs(n),vec3(4.));
    w/=w.x+w.y+w.z;
    vec4 rock=texture(granite,p.zy)*w.x+texture(granite,p.xz)*w.y+texture(granite,p.xy)*w.z;
    vec3 grain=texture(pigment,(p.xy+p.zz*.7)*.23).rgb;
    float rim=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
    vec3 col=COLOR.rgb;
    ROUGHNESS=.85;
    SPECULAR=.25;
    if(COLOR.a<.15) {
        float beat=.82+.18*sin(TIME*1.3+world.x*.05+world.y*.09);
        EMISSION=col*(1.25+1.9*vale_night)*beat*glow;
        col*=.3;
    } else if(COLOR.a<.4) {
        EMISSION=col*(.20+.30*rim+.85*vale_night*(.6+.4*sin(TIME*.7+world.x*.11+world.z*.07)))*glow;
        col*=.80+.35*grain.b;
    } else if(COLOR.a<.6) {
        // Cut crystal: sky on the edges, slow bands of light through the core.
        vec3 inner=texture(pigment,p.xy*.9+p.zz*.6+VIEW.xy*.05).rgb;
        float crack=1.-smoothstep(.004,.04,abs(inner.b+.14*inner.r-.52));
        float band=pow(.5+.5*sin(world.y*.055+grain.r*5.-TIME*.55),6.);
        col*=.50+.65*inner.b+.35*rock.r;
        EMISSION=COLOR.rgb*(.16+.55*rim+.38*band+.30*crack)*(1.+.9*vale_night)*glow;
        ROUGHNESS=.16;
        METALLIC=.2;
        SPECULAR=.6;
    } else if(COLOR.a<.85) {
        float worn=smoothstep(.40,.74,grain.g*.6+rock.r*.45);
        col=mix(col,vec3(.16,.36,.31),worn*.30)*(.62+.6*rock.r);
        METALLIC=.72;
        ROUGHNESS=mix(.26,.62,worn);
        EMISSION=COLOR.rgb*(.10+.22*rim);
    } else {
        // Soot settles in the hollows of the grain.
        col*=tint*(.34+.86*rock.r)*(.62+.62*grain.b);
        EMISSION=col*.07;
    }
    float cover=snow*smoothstep(.45,.72,n.y*.8+.3*grain.r)*step(.15,COLOR.a);
    col=mix(col,vec3(.78,.86,.95),cover);
    ALBEDO=col;
}
