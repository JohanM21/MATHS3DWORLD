// Match generate_vale.py and the local HeightMapShape3D in sunvale.gd.
uniform sampler2D watershed : filter_linear, repeat_disable;
uniform sampler2D pigment : filter_linear_mipmap, repeat_enable;
vec4 field(vec2 p) {
    return textureLod(watershed, (p * 0.5 + 896.5) / 1793.0, 0.0);
}
float elevation(vec4 data) {
    return dot(data.rg, vec2(256.0, 1.0)) * (255.0 / 32.0) - 32.0;
}
float rampart(vec2 p) {
    vec2 d = abs(p)-vec2(92.,80.);
    return max(d.x,d.y);
}
float city(vec2 p) {
    float d = min(rampart(p-vec2(64.,-62.)), min(rampart(p-vec2(-556.,-344.)),rampart(p-vec2(612.,-472.))));
    return 1.0-smoothstep(-1.,1.,d);
}
