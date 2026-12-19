// Match generate_vale_realms.py and the moving HeightMapShape3D in sunvale.gd.
uniform sampler2D watershed : filter_linear, repeat_disable;
uniform sampler2D pigment : filter_linear_mipmap, repeat_enable;
vec4 field(vec2 p) {
    return textureLod(watershed, p * (0.5 / 4095.0) + 0.5, 0.0);
}
float elevation(vec4 data) {
    return dot(data.rg, vec2(256.0, 1.0)) * (255.0 / 32.0) - 32.0;
}
float rampart(vec2 p) {
    vec2 d = abs(p)-vec2(92.,80.);
    return max(d.x,d.y);
}
// Marsh vegetation is placed around the wharves in vale_settlements.gd.
// Suppress the moving grass layer on planks and below the waterline.
bool marsh_floor(vec2 point, float h) {
    vec2 p=point-vec2(-2420.,1940.);
    if(abs(p.x)>152. || abs(p.y)>135.) return false;
    return h<63.6 || (abs(p.y-77.)<3. && p.x>=-77. && p.x<0.)
        || (abs(p.y-43.)<3. && p.x<=87. && p.x>0.)
        || (abs(p.x+32.)<3. && p.y<0. && p.y>=-46.);
}
float city(vec2 p) {
    float d = min(rampart(p-vec2(64.,-62.)), min(rampart(p-vec2(-556.,-344.)),rampart(p-vec2(612.,-472.))));
    d=min(d,rampart(p-vec2(0.,2700.)));
    vec2 port=abs(p-vec2(2440.,1847.))-vec2(335.,158.);
    d=min(d,max(port.x,port.y));
    return 1.0-smoothstep(-1.,1.,d);
}
// Outer regions meet along broad shoulders so paths cross gradual changes of soil.
vec4 regions(vec2 p) {
    float outer=smoothstep(1130.,1510.,length(p));
    float sides=outer*smoothstep(-140.,140.,abs(p.x)-.55*abs(p.y));
    float north=1.-smoothstep(-130.,130.,p.y);
    float west=1.-step(0.,p.x);
    return vec4(sides*north*west,sides*north*(1.-west),sides*(1.-north)*west,outer-sides);
}
