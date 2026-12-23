shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
global uniform float vale_night; // 0 day, 1 night (vale_enchantment.gd)
uniform sampler2D pigment : filter_linear_mipmap,repeat_enable;
void vertex(){
    vec3 side=normalize(vec3(INV_VIEW_MATRIX[0].x,0.,INV_VIEW_MATRIX[0].z));
    VERTEX=side*VERTEX.x+vec3(0.,VERTEX.y,0.);
}
void fragment(){
    vec2 p=vec2(UV.x,UV.y+TIME*.018);
    vec3 puff=texture(pigment,p*.36).rgb;
    vec3 fine=texture(pigment,p*1.1-vec2(.003,.004)*TIME).rgb;
    float height=1.-UV.y;
    float x=abs(UV.x-.5+(puff.b-.5)*.24+.12*sin(4.*height));
    float edge=x/(.09+.35*height)+.67*(puff.r-.5)+.46*(fine.r-.5);
    ALPHA=.92*(1.-smoothstep(.18,1.,edge))*(1.-smoothstep(.52,1.,height));
    ALBEDO=mix(vec3(1.81,.32,.052),vec3(.069,.054,.072)*(.41+1.6*puff.r),smoothstep(.02,.23,height+.08*fine.b));
    ALBEDO*=mix(vec3(1.),vec3(.30,.27,.44)+vec3(1.4,.4,.1)*(1.-smoothstep(0.,.3,height)),vale_night);
}
