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
// FLOWER FIELDS: great drifts of one colour each, shared by the hills (to the
// horizon) and the meadow (real flowers up close), so both always agree.
// rgb = petal colour, a = how thickly this spot is planted.
vec4 bloom_field(vec2 p, vec4 zone) {
    // High mips: broad, calm shapes. Sharp ones turned into contour lines.
    vec3 far=textureLod(pigment,p*.00115+.21,4.).rgb;
    vec3 mid=textureLod(pigment,p*.0061+.57,3.).rgb;
    vec3 wide=textureLod(pigment,p*.00043+.09,4.).rgb;
    // Long flowing edges, like paint pulled along the contour of the land.
    float drift=far.r*.62+mid.b*.46;
    float a=smoothstep(.54,.60,drift);
    float pick=clamp((wide.r+.06*(mid.r-.5)-.5)*2.6+.5,0.,1.);
    vec3 col=mix(vec3(.36,.20,.86),vec3(.98,.60,.05),smoothstep(.36,.39,pick));  // lupin, buttercup
    col=mix(col,vec3(.93,.10,.09),smoothstep(.55,.58,pick));                      // poppy
    col=mix(col,vec3(.93,.88,.80),smoothstep(.74,.77,pick));                      // daisy
    vec3 rose=mix(vec3(.98,.30,.48),vec3(.98,.68,.74),step(.5,pick));
    vec3 prism=mix(vec3(.13,.72,.92),vec3(.62,.20,.96),step(.5,pick));
    vec3 jade=mix(vec3(.98,.42,.10),vec3(.96,.84,.26),step(.5,pick));
    float delta=clamp(1.-zone.x-zone.y-zone.z-zone.w,0.,1.)*smoothstep(1130.,1510.,length(p));
    col=mix(col,jade,delta);
    col=mix(col,prism,zone.z);
    col=mix(col,rose,zone.w*step(0.,p.y));
    a=max(a,zone.w*step(0.,p.y)*smoothstep(.46,.58,drift));
    a*=(1.-zone.x)*(1.-zone.y);
    return vec4(col,a);
}
// Colour of living grass. The same value tints the soil under each blade, so
// thin grass never uncovers a differently coloured ground.
vec3 pasture_tint(vec2 p, vec4 zone) {
    vec3 a=textureLod(pigment,p*.0016,1.).rgb;
    vec3 b=textureLod(pigment,p*.017,1.).rgb;
    float dry=clamp(a.b*.64+a.r*.52+b.b*.38-.29,0.,1.);
    vec3 col=mix(vec3(.024,.128,.040),vec3(.185,.365,.050),dry);
    col=mix(col,vec3(.46,.40,.075),smoothstep(.62,.97,a.r+b.r*.19)*.55);
    col=mix(col,mix(vec3(.030,.125,.170),vec3(.185,.170,.420),dry),zone.z);
    col=mix(col,mix(vec3(.070,.200,.055),vec3(.30,.36,.110),dry),zone.w*step(0.,p.y)*.8);
    return col;
}
