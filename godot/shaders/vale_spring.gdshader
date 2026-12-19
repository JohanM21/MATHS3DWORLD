shader_type spatial;
render_mode unshaded;
uniform sampler2D pigment : filter_linear_mipmap,repeat_enable;
varying vec2 p;
void vertex(){ p=VERTEX.xz; }
void fragment(){
    vec3 a=texture(pigment,p*.024+vec2(.01,-.013)*TIME).rgb;
    vec3 b=texture(pigment,p*.055+vec2(-.016,.005)*TIME).rgb;
    float light=pow(1.-abs(a.r+b.g-1.),12.);
    float shine=pow(1.-max(0.,dot(NORMAL,VIEW)),3.);
    ALBEDO=mix(vec3(.008,.045,.147),vec3(.039,.44,.51),a.b);
    ALBEDO+=vec3(.14,.46,.74)*(light*.53+shine);
}
