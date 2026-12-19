shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform int realm;
varying vec4 tint;
void vertex(){
    float seed=INSTANCE_CUSTOM.w;
    float t=TIME*(.63+seed*.67);
    vec3 speed=vec3(.56,-.63,.19);
    float width=.072;
    tint=vec4(1.,.34,.53,.88);
    if(realm==2){ width=.046; speed.y=-1.24; tint=vec4(1.,1.,1.,.82); }
    if(realm==3){ width=.037; speed.y=1.36; tint=vec4(3.,.61,.062,.92); }
    if(realm==6){ width=.033; speed=vec3(.14,.28,.05); tint=vec4(.47,1.3,1.9,.76); }
    // Wrap at the edge of the volume so particles stay put as the player runs.
    vec3 box=vec3(32.,16.,32.);
    vec3 pos=INSTANCE_CUSTOM.xyz*box+speed*t+vec3(sin(t+seed*79.),.2*cos(t),cos(t*1.1));
    pos=mod(pos-MODEL_MATRIX[3].xyz+box*.5,box)-box*.5;
    tint.a*=1.-smoothstep(.58,.99,length(pos/box)*2.);
    float a=seed*42.+t*1.5;
    vec2 uv=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)))*VERTEX.xy;
    uv.x*=.57+.32*sin(a);
    VERTEX=pos+mat3(INV_VIEW_MATRIX)*vec3(uv*width,0.);
}
void fragment(){
    ALBEDO=tint.rgb;
    ALPHA=tint.a*(1.-smoothstep(.23,.5,length(UV-.5)));
}
