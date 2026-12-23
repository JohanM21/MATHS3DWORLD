shader_type spatial;
// Light-only shapes. mode 0: the white stag, 1: beam over a riddle circle,
// 2: line of light on the ground (UV.x runs along the ring).
render_mode unshaded, blend_add, depth_draw_always, shadows_disabled, cull_disabled, fog_disabled;
uniform int mode = 0;
uniform sampler2D pigment : filter_linear_mipmap,repeat_enable;
instance uniform vec3 aura : source_color = vec3(.55,.8,1.);
instance uniform float presence = 1.;
global uniform float vale_night;
varying vec3 pos;
void vertex() {
    pos=VERTEX;
    if(mode==0) {
        // Leaving, the stag unravels upward into the wind.
        float gone=1.-presence;
        VERTEX+=NORMAL*gone*.35+vec3(sin(pos.y*7.+TIME*3.),1.6,cos(pos.y*6.+TIME*2.))*gone*gone*.7;
        VERTEX+=NORMAL*.006*sin(TIME*2.+pos.y*9.);
    } else if(mode==1) {
        // Turn the ribbon to face the viewer around its upright axis.
        vec3 side=normalize(cross(vec3(0.,1.,0.),CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz));
        VERTEX=side*VERTEX.x+vec3(0.,VERTEX.y,0.);
    }
}
void fragment() {
    if(mode==0 && !FRONT_FACING) discard;
    float light=0.;
    if(mode==0) {
        float rim=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),1.7);
        vec3 smoke=texture(pigment,vec2(pos.z*.21+pos.x*.2,pos.y*.19-TIME*.05)).rgb;
        if(smoke.r+.22<1.25*(1.-presence)) discard;
        light=.16+1.15*rim+.34*smoothstep(.45,.75,smoke.b);
        light*=mix(1.25,.95,vale_night)*mix(.45,1.,smoothstep(.0,.9,pos.y));
        if(COLOR.a<.5) light=2.1+.5*sin(TIME*2.3+pos.y*4.);
        light*=smoothstep(0.,.3,presence);
        ALBEDO=mix(aura,vec3(1.),.35*rim)*light;
    } else if(mode==1) {
        float x=abs(UV.x-.5)*2.;
        float smoke=texture(pigment,vec2(UV.x*.4,UV.y*2.-TIME*.05)).b;
        light=(exp(-x*7.)+1.3*exp(-x*42.))*(1.-x)*(.55+.8*smoke);
        light*=smoothstep(0.,.42,UV.y)*presence*mix(.42,1.,vale_night);
        ALBEDO=aura*light;
    } else {
        // Double line with ticks, and a brighter pulse travelling round.
        float x=abs(UV.y-.5)*2.;
        float line=1.-smoothstep(.04,.13,abs(x-.8));
        float tick=step(.62,fract(UV.x*84.))*(1.-smoothstep(.36,.42,x));
        float diamond=1.-smoothstep(.35,.42,x+abs(fract(UV.x*21.)-.5)*3.);
        float run=pow(fract(UV.x-TIME*.045),9.);
        light=(line+.55*tick+diamond)*(.34+.5*presence+1.3*run)*mix(.65,1.,vale_night);
        ALBEDO=aura*light;
    }
}
