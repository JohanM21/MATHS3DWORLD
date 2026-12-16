shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
varying vec3 pos;
void vertex() {
    pos = VERTEX;
}
void fragment() {
    // Twin fibre tracks on each side pane. Short bright heads leave long tails.
    float x = abs(pos.x);
    float d = min(abs(x-2.65),abs(x-2.86));
    float phase = fract((pos.y-TIME*8.0)/13.0 + step(2.76,x)*0.36);
    float trail = pow(phase,6.0);
    float core = 1.0-smoothstep(0.012,0.022+fwidth(x),d);
    float glow = exp2(-12.0*d);
    vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
    float rim = pow(1.0-abs(dot(n,VIEW)),3.0);
    vec3 hue = mix(vec3(0.01,0.74,1.0),vec3(0.83,0.02,0.58),step(2.76,x));
    ALBEDO = hue*(0.39+trail*3.0+core*0.7);
    ALPHA = clamp(0.035+rim*0.14+core*(0.36+trail)+glow*trail*0.45,0.0,1.0);
}
