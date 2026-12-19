shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D granite : filter_linear_mipmap,repeat_enable;
uniform sampler2D pigment : filter_linear_mipmap,repeat_enable;
varying vec3 world;
varying flat float kind;

void vertex(){
    world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    kind=UV.x;
    if(kind==3.) VERTEX.x+=UV.y*UV.y*.27*sin(TIME*1.6+world.z*.8+world.x*.6);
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
        float facet=clamp(.6+n.x*.27+n.z*.38,.1,1.);
        col=mix(col,vec3(.76,.97,1.),.28*edge+.36*smoothstep(.71,1.,UV.y));
        EMISSION=col*(.18+facet*.61+vein*.34+edge*.94)*(.22+UV.y);
        col*=.32+.54*UV.y;
        ROUGHNESS=.14;
        METALLIC=.28;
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
