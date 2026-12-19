shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "res://shaders/vale_reveal.gdshaderinc"
uniform sampler2D masonry : filter_linear_mipmap,repeat_enable;
uniform sampler2D oak : filter_linear_mipmap,repeat_enable;
uniform sampler2D pigment : filter_linear_mipmap,repeat_enable;
varying vec3 local;
varying vec3 face;
varying flat float kind;
varying flat float tint;

void vertex(){
    local=VERTEX;
    face=NORMAL;
    kind=UV.x;
    tint=fract(dot(MODEL_MATRIX[3].xz,vec2(.157,.071)));
    // Sample the shared edge by position so adjacent cloth strips stay sewn.
    if(kind==4.) VERTEX.y+=smoothstep(.15,2.,local.y)*.065*
        sin(2.4*TIME+local.x*2.+local.z*1.3+tint*8.);
    // POP-IN: each building settles in/out on its own distance (vale_reveal).
    VERTEX*=reveal_amount(MODEL_MATRIX[3].xyz);
}
void fragment(){
    vec3 n=abs(face);
    vec2 p=n.y>.83?local.xz:vec2(n.x>n.z?local.z:local.x,local.y);
    vec4 brick=texture(masonry,p/5.6);
    vec3 dust=texture(pigment,p*.037+vec2(tint,.16)).rgb;
    vec3 col=COLOR.rgb*(.85+.22*tint);
    ROUGHNESS=.84;
    if(kind==1.){
        vec4 grain=texture(oak,p*vec2(.42,.12));
        col*=.52+.88*grain.r;
        col*=.81+.19*smoothstep(.01,.06,abs(fract(p.x*3.)-.5));
    }else if(kind==2.){
        METALLIC=.64;
        ROUGHNESS=.33;
        col*=.7+.5*dust.g;
    }else if(kind==4.){
        col*=.7+.61*dust.g;
        EMISSION=.09*col;
    }else if(kind==5.){
        EMISSION=col*2.7;
    }else if(kind==6.){
        // Arched window recesses and paired shutters across the port blocks.
        // The balconies and awnings are mesh geometry at street level.
        col*=.43+.38*brick.r+.56*dust.r;
        col*=mix(vec3(.82,.59,.48),vec3(1.,1.,.94),smoothstep(.0,.52,tint));
        if(n.y<.3){
            vec2 q=vec2(mod(p.x+1.75,3.5)-1.75,mod(p.y,4.)-1.96);
            float arch=max(length(vec2(q.x,max(q.y-.49,0.)))-.63,-1.05-q.y);
            vec3 glass=mix(vec3(.021,.046,.069),vec3(.091,.161,.173),dust.b);
            float trim=1.-smoothstep(.032,.065,min(abs(q.x),abs(q.y-.42)));
            if(arch<.14) col=arch<0.?mix(glass,vec3(.22,.15,.082),trim):vec3(.72,.58,.36);
            if(abs(q.x)>.79 && abs(q.x)<1.17 && abs(q.y+.23)<.85)
                col=mix(vec3(.205,.065,.028),vec3(.037,.16,.173),step(.31,tint))*(.75+.23*sin(q.y*32.));
            col*=.69+.31*smoothstep(.0,.44,2.-q.y);
        }
    }else if(kind==7.){
        col*=.76+.45*dust.b;
        if(local.y>4. && n.y>.45) col=mix(col,vec3(.72,.82,.96),.87);
    }else if(kind==8.){
        col*=.68+.54*dust.r+.13*sin(p.x*64.+dust.b*3.);
    }else{
        col*=.23+1.03*brick.r+.37*dust.b;
    }
    ALBEDO=col*mix(.56,1.,smoothstep(-.4,1.4,local.y+.36*dust.r));
}
