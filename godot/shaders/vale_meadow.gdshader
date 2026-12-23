shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
#include "res://shaders/vale_map.gdshaderinc"
#include "res://shaders/vale_wind.gdshaderinc"
global uniform float vale_night; // 0 day, 1 night (vale_enchantment.gd)
uniform vec4 clearing; // x, z, radius of the riddle circle nearby (vale_circles.gd)
uniform sampler2D blades : filter_linear_mipmap,repeat_disable;
uniform bool flowers = false;
uniform vec3 walker;
// POP-IN: grass is drawn as two camera-wrapped rings. The inner one is dense;
// the outer one (sunvale.gd `_meadow(.., true)`) uses fewer, larger clumps and
// grows in exactly where the inner ring thins out, so grass no longer appears
// 14-21 m from the camera. band = fade-in start/end, fade-out start/end (m).
uniform float tile = 42.;
uniform vec4 band = vec4(.39,1.32,14.,21.);
uniform float clump = 1.;
varying vec3 paint;
varying float glint;
varying float ember;
float plant_size(vec2 p, float radius, float h, float road, out vec4 zone) {
    float size=clump*(1.-smoothstep(band.z,band.w,radius))*smoothstep(band.x,band.y,radius);
    zone=regions(p);
    size*=1.-zone.x-zone.y;
    if(zone.z>0.){
        if(marsh_floor(p,h)) size=0.;
        vec2 cave=p.x < -2900. ? abs(p-vec2(-3330.,2500.))/.74 : abs(p-vec2(-2420.,2370.));
        size*=smoothstep(172.,209.,max(cave.y,3.*cave.x));
    }
    size*=(1.-smoothstep(.17,.61,road))*(1.-city(p))*smoothstep(1.9,4.6,h)*(1.-smoothstep(110.,155.,h));
    size*=smoothstep(clearing.z*.82,clearing.z+.01,distance(p,clearing.xy));
    return size;
}
void vertex() {
    // Recycle individual clumps beyond the fade radius. Roots remain still.
    vec2 sample_pos=INSTANCE_CUSTOM.xy*tile;
    vec2 delta=mod(sample_pos-CAMERA_POSITION_WORLD.xz+tile*.5,tile)-tile*.5;
    vec2 p=CAMERA_POSITION_WORLD.xz+delta;
    float radius=length(delta);
    vec4 data=field(p);
    float h=elevation(data);
    vec3 root_pos=vec3(p.x,h-.025,p.y);
    // Neither ring casts shadows. Skip wind, petals and tint outside the
    // band or behind the camera, allowing room for the tallest bending tuft.
    vec4 zone;
    float size=0.;
    if(radius<band.w && radius>band.x && dot(root_pos-CAMERA_POSITION_WORLD,INV_VIEW_MATRIX[2].xyz)<2.) {
        size=plant_size(p,radius,h,data.b,zone);
    }
    if(size<.001) {
        VERTEX=root_pos;
    } else {
        float seed=INSTANCE_CUSTOM.w;
        float scale=INSTANCE_CUSTOM.z;
        vec3 patch=textureLod(pigment,p*.008,0.).rgb;
        float t=clamp(VERTEX.y*2.,0.,1.);
        float gust=breeze(p,TIME);
        vec3 local=VERTEX;
        float a=seed*TAU;
        local.xz=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)))*local.xz;
        float height=.36+.47*scale+.61*patch.b;
        local.y*=height;
        local.xz+=vec2(.17,.055)*t*t*gust*height;
        local.y-=.056*gust*gust*t*t;
        vec2 away=p-walker.xz;
        float contact=1.-smoothstep(.06,.68,length(vec3(away,walker.y-h)));
        local.xz+=away*contact*t*.89;
        local.y-=contact*t*.25;
        // Roots take the exact colour of the hill below (vale_map.gdshaderinc).
        vec3 turf=pasture_tint(p,zone,textureLod(pigment,p*.0016,1.).rgb,textureLod(pigment,p*.017,1.).rgb);
        vec3 root=turf*vec3(.38,.51,.62);
        vec4 bloom=bloom_field(p,zone);
        if (flowers) {
            // Dense inside the painted fields, a few strays everywhere else.
            size*=max(smoothstep(.10,.55,bloom.a),step(.86,scale)*.8)*(1.05+.75*fract(seed*7.3)*bloom.a);
            vec3 petals=mix(bloom.rgb,vec3(.95,.88,.68),smoothstep(.76,.97,scale)*.79);
            petals=mix(petals,vec3(.52,.118,.008),UV.y*UV.y);
            paint=mix(root,petals*(.73+.47*fract(seed*13.)),UV.x);
            local.y+=local.x*(seed-.5)*UV.x;
        } else {
            UV.x=(UV.x+floor(seed*3.999))*.25;
            vec3 straw=mix(turf*1.18,turf*1.25+vec3(.10,.085,.012),smoothstep(.40,.95,patch.b*.55+seed*.33+patch.g*.27));
            // Tips blush with the colour of the field they stand in.
            straw=mix(straw,bloom.rgb*.8,bloom.a*.26*step(.45,seed));
            paint=mix(root,straw,smoothstep(-.04,.42,VERTEX.y));
        }
        glint=t*gust;
        // Night: waves of cold light ride the gusts, and wake under the walker.
        float near=1.-smoothstep(.3,3.4,distance(vec3(p.x,h,p.y),walker));
        ember=vale_night*t*t*(1.5*pow(max(0.,gust-.12),4.)*smoothstep(.42,.72,patch.b+.2*seed)+near*(.35+.65*seed));
        paint*=data.a*(.68+.37*patch.b);
        VERTEX=root_pos+size*local;
        NORMAL=normalize(vec3(-.32*gust,1.,.18*sin(a)));
    }
}
void fragment() {
    vec3 col=paint;
    if (!flowers) {
        // The two sides of a bent blade share light through its thin tissue.
        if (!FRONT_FACING) NORMAL=-NORMAL;
        vec3 leaf=texture(blades,UV,-.58).rgb;
        if (leaf.r<.31) discard;
        col*=.72+.35*leaf.g+.24*leaf.b;
        col=mix(col,vec3(.46,.382,.159),smoothstep(.915,.99,leaf.g));
    }
    ALBEDO=col;
    EMISSION=col*(.127+.19*glint)*(1.-.8*vale_night)+vec3(.03,.42,.47)*ember;
    if(flowers) EMISSION+=col*vec3(.9,1.1,1.9)*vale_night*UV.x*.66;
}
