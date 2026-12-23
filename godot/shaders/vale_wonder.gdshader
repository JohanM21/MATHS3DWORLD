shader_type spatial;
// Solid wonders. kind 0: bark of the world tree, 1: colossal chess piece,
// 2: sky leviathan, 3: riddle stones and altar.
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
uniform int kind = 0;
uniform sampler2D granite : filter_linear_mipmap,repeat_enable;
uniform sampler2D pigment : filter_linear_mipmap,repeat_enable;
uniform vec3 stone : source_color = vec3(.82,.76,.67);
instance uniform vec3 aura : source_color = vec3(.55,.8,1.);
instance uniform float lit = 0.;     // kind 3: how awake the stone is
instance uniform float phase = 0.;   // kind 2: swimming offset
global uniform float vale_night;
global uniform float vale_stars;
varying vec3 pos;
varying vec3 wn;
varying float size;
void vertex() {
    pos=VERTEX;
    size=length(MODEL_MATRIX[1].xyz);
    if(kind==2) {
        // The wave grows toward the flukes. Fins row at the same pace, later.
        float t=TIME*.62+phase;
        float tail=smoothstep(-20.,95.,pos.z);
        VERTEX.y+=sin(t-pos.z*.031)*(.9+10.5*tail*tail);
        float fin=max(0.,abs(pos.x)-15.)*(1.-smoothstep(5.,30.,pos.z));
        VERTEX.y+=fin*.34*sin(t+.9);
        VERTEX.x-=sign(pos.x)*fin*.07*(1.+sin(t+.9));
    }
    if(kind==3 && COLOR.a<.1) VERTEX.y+=.09*sin(TIME*1.1+MODEL_MATRIX[3].x);
    wn=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment() {
    vec3 n=normalize(wn);
    if(!FRONT_FACING) { NORMAL=-NORMAL; n=-n; }
    vec3 p=pos*(kind==1 ? size*.012 : (kind==0 ? .045 : .31));
    vec3 w=pow(abs(n),vec3(4.));
    w/=w.x+w.y+w.z;
    vec4 rock=texture(granite,p.zy)*w.x+texture(granite,p.xz)*w.y+texture(granite,p.xy)*w.z;
    vec3 grain=texture(pigment,(p.xy+p.zz*.7)*.21).rgb;
    float rim=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
    vec3 col=COLOR.rgb;
    ROUGHNESS=.86;
    SPECULAR=.25;
    if(kind==0) {
        // Pearly bark with sap that climbs in slow pulses.
        float ridge=texture(granite,vec2(atan(pos.z,pos.x)*1.9+pos.y*.006,pos.y*.011)).r;
        float furrow=texture(granite,vec2(atan(pos.z,pos.x)*3.1,pos.y*.027+grain.g*.2)).g;
        col*=(.10+.55*rock.r*rock.r+.55*ridge*ridge+.35*smoothstep(.35,.7,furrow))*mix(vec3(.62,.66,.86),vec3(1.05,.98,.96),smoothstep(-6.,60.,pos.y));
        float vein=1.-smoothstep(.004,.045,abs(grain.b+.35*ridge-.66));
        float sap=pow(.5+.5*sin(pos.y*.055-TIME*.7+grain.r*3.),5.);
        EMISSION=mix(vec3(.18,.85,1.),vec3(1.,.7,.25),step(126.5,vale_stars))*vein*(.10+sap)*(.16+1.7*vale_night);
        EMISSION+=col*.07;
    } else if(kind==1) {
        // Weathered giants: streaks below every ledge, moss on every shoulder.
        float run=texture(pigment,vec2(atan(pos.z,pos.x)*1.4,pos.y*.11)).g;
        col=stone*(.36+.74*rock.r)*(.66+.55*run);
        float moss=smoothstep(.52,.80,n.y*.62+grain.r*.55+.18*rock.a);
        col=mix(col,vec3(.085,.145,.055),moss*.85);
        col*=mix(.55,1.,smoothstep(0.,.55,pos.y));
        // Hairline cracks remember the game.
        float crack=1.-smoothstep(.002,.018,abs(grain.b-.5));
        col*=1.-.55*crack;
        EMISSION=aura*crack*vale_night*1.3*(.5+.5*sin(TIME*.4+pos.y*5.))+aura*rim*vale_night*.09;
    } else if(kind==2) {
        if(COLOR.a<.2) {
            EMISSION=col*(1.3+2.4*vale_night)*(.8+.2*sin(TIME*1.4+pos.z*.3));
        } else if(COLOR.a<.7) {
            // The night sky swims inside its hide, constellations and all.
            vec3 q=pos*.55;
            vec3 id=floor(q);
            float s=fract(sin(dot(id,vec3(12.99,78.23,37.72)))*43758.55);
            float star=step(.90,s)*(1.-smoothstep(.05,.30,length(fract(q)-.5)));
            float band=1.-smoothstep(.015,.05,abs(fract(pos.z*.036+.10*cos(pos.y*.35))-.5));
            float back=smoothstep(-3.,6.,pos.y);
            col*=.78+.4*grain.b;
            col=mix(col,vec3(.86,.62,.30),band*back*.7);
            EMISSION=vec3(.52,.82,1.3)*star*back*(.35+2.4*vale_night)+vec3(.95,.62,.25)*band*back*vale_night*.55;
            EMISSION+=mix(vec3(.10,.12,.21),vec3(.12,.24,.52),vale_night)*rim*1.6+col*.10;
            ROUGHNESS=.5;
        } else {
            EMISSION=col*(.10+.10*vale_night);
        }
    } else {
        if(COLOR.a<.1) {
            col=aura;
            EMISSION=aura*(.55+2.2*lit+.5*sin(TIME*1.8));
        } else if(COLOR.a<.6) {
            METALLIC=.5;
            ROUGHNESS=.33;
            EMISSION=col*.16+aura*lit*1.1;
        } else {
            col*=.36+.92*rock.r+.2*grain.g;
            col=mix(col,vec3(.10,.17,.07),smoothstep(.56,.85,n.y*.5+grain.r*.6+.2*rock.a)*(1.-lit)*.8);
            // Runes flow up the faces once the stone is awake.
            vec2 cell=vec2(pos.x*4.+pos.z*2.,pos.y*3.2);
            vec2 id=floor(cell);
            vec2 f=fract(cell)-.5;
            float s=fract(sin(dot(id,vec2(41.3,289.1)))*4375.5);
            float bar=min(abs(f.x-.18*sin(s*40.)),abs(f.y*(s>.5?1.:-1.)-f.x));
            float rune=(1.-smoothstep(.035,.075,bar))*step(max(abs(f.x),abs(f.y)),.34)*step(.34,s);
            rune*=smoothstep(.62,.8,pos.y)*(1.-smoothstep(2.2,2.45,pos.y));
            EMISSION=aura*rune*(.10+.35*vale_night+lit*(1.5+.7*sin(TIME*1.6-pos.y*2.)));
        }
    }
    ALBEDO=col;
}
