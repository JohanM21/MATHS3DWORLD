shader_type spatial;
render_mode unshaded;
uniform sampler2D pigment : filter_linear_mipmap,repeat_enable;
uniform bool marsh = false;
global uniform vec4 vale_zenith;  // the realm sky (vale_realms.gd), mirrored by the marsh
global uniform vec4 vale_horizon;
global uniform float vale_night;
varying vec2 p;
void vertex(){ p=VERTEX.xz; }
void fragment(){
    vec3 a=texture(pigment,p*.024+vec2(.01,-.013)*TIME).rgb;
    vec3 b=texture(pigment,p*.055+vec2(-.016,.005)*TIME).rgb;
    float light=pow(1.-abs(a.r+b.g-1.),12.);
    float shine=pow(1.-max(0.,dot(NORMAL,VIEW)),3.);
    ALBEDO=mix(vec3(.008,.045,.147),vec3(.039,.44,.51),a.b);
    ALBEDO+=vec3(.14,.46,.74)*(light*.53+shine);
    if(marsh){
        // Still, dark water that takes its colour from the sky of Prism Hollow.
        vec3 eye=normalize((INV_VIEW_MATRIX*vec4(VIEW,0.)).xyz);
        vec3 n=normalize(vec3((a.r-.5)*.22+(b.r-.5)*.12,1.,(a.g-.5)*.22+(b.b-.5)*.12));
        float up=abs(reflect(-eye,n).y);
        vec3 sky=mix(vale_horizon.rgb,vale_zenith.rgb,1.-exp(-up*4.6))+vec3(.30,.07,.34)*smoothstep(.45,.75,a.b+.3*b.r-.1);
        sky*=mix(.62,.20,vale_night);
        float mirror=.07+.66*pow(1.-clamp(dot(n,eye),0.,1.),2.6);
        ALBEDO=mix(mix(vec3(.010,.030,.075),vec3(.030,.120,.170),a.b),sky,mirror);
        ALBEDO+=vec3(.10,.55,.62)*light*.22;
    }
}
