shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D stone : repeat_enable,filter_linear_mipmap;
uniform sampler2D noise_map : repeat_enable,filter_linear_mipmap;
global uniform float vale_night;
global uniform float vale_dusk;
varying vec3 pos;
varying flat float kind;

void vertex() {
    pos=VERTEX;
    kind=UV.x;
}
void fragment() {
    vec3 n=mat3(INV_VIEW_MATRIX)*NORMAL;
    vec3 col=COLOR.rgb;
    if (kind==4.) {
        vec3 spray=texture(noise_map,pos.xz*.19+vec2(TIME*.023,-TIME*.11)).rgb;
        if(UV.y>spray.r*.7+spray.b*.66) discard;
        col=vec3(.39,.66,.68)*(.41+.76*spray.g);
        EMISSION=col*mix(vec3(.39),vec3(.12,.29,.48),vale_night);
    } else if (kind==3.) {
        // Phase follows fall time. Thin threads of foam stretch near the pool.
        vec2 st=vec2(pos.x*.092,UV.y*.54-TIME*.19);
        vec3 stream=texture(noise_map,st).rgb;
        float foam=texture(noise_map,st*vec2(2.7,1.52)+stream.rg*.026).b;
        float side=abs(mod(pos.x+16.,32.)-16.)/(3.+1.8*UV.y*UV.y);
        float streak=texture(noise_map,st*vec2(4.2,1.08)+.07*stream.rg).r;
        float froth=smoothstep(.41,.78,.47*foam+.35*stream.b+.27*streak+.08*UV.y);
        if(side>.73+.38*stream.g || foam<.29*UV.y) discard;
        col=mix(vec3(.009,.106,.161),vec3(.50,.72,.74),froth);
        EMISSION=col*mix(vec3(.32),vec3(.11,.40,.76),vale_night);
        ROUGHNESS=.22;
    } else if (kind==2.) {
        EMISSION=col*(.46+.93*vale_dusk+3.1*vale_night);
    } else if (kind==1.) {
        METALLIC=.64;
        ROUGHNESS=.29;
    } else {
        vec2 uv=abs(n.y)>.78 ? pos.xz : vec2(abs(n.z)>abs(n.x)?pos.x:pos.z,pos.y);
        vec4 blocks=texture(stone,uv*.14);
        vec3 weather=texture(noise_map,uv*vec2(.041,.009)).rgb;
        float wet=1.-smoothstep(.15,4.,pos.y+weather.r*2.-1.);
        float moss=smoothstep(.57,.72,weather.r*.72+.5*blocks.a)*(1.-smoothstep(3.,8.,pos.y));
        col=mix(col,vec3(.075,.124,.047),moss);
        col*=mix(vec3(1.),vec3(.16,.29,.26),wet)*(.14+blocks.r*.98+weather.g*.48);
        NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(blocks.g-.5,blocks.b-.5,.0)*.43);
        col*=1.-.24*smoothstep(33.,35.,pos.y)*(1.-step(35.,pos.y));
        ROUGHNESS=.85-.47*wet;
    }
    ALBEDO=col;
}
