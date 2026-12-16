// Celestial stained glass. Dimensions in metres match generate_castle_hall.py.
shader_type spatial;
render_mode cull_disabled, shadows_disabled, unshaded;

uniform float energy = 3.2;
varying vec3 world_pos;
const vec3 GOLD = vec3(1.0, .52, .087);
const vec3 ICE = vec3(.54, .91, 1.0);
const vec3 INK = vec3(.006, .003, .024);

void vertex() {
    world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash21(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

float stroke(float d, float width, float aa) {
    return 1.0 - smoothstep(width-aa, width+aa, abs(d));
}

// A dark eclipse with a solar corona, a silver crescent or a banded gas giant.
vec3 icon(vec2 p, float kind, float aa) {
    float r = length(p);
    float a = atan(p.y, p.x+.00001);
    vec3 col = INK + vec3(.025,.037,.19)*r;
    float rays = abs(cos(12.0*a));
    float reach = .58 + (.25+.12*cos(8.0*a))*pow(rays, 8.0);
    if (kind < .5) {
        col = mix(col, GOLD, 1.0-smoothstep(reach-aa,reach+aa,r));
        col = mix(col, INK, 1.0-smoothstep(.48-aa,.48+aa,r));
        col += vec3(1,.74,.36)*stroke(r-.52,.03,aa);
    } else if (kind < 1.5) {
        float moon = max(r-.66, .596-length(p-vec2(.26,.16)));
        col = mix(col, ICE, 1.0-smoothstep(-aa,aa,moon));
        vec2 s = abs(p-vec2(.34,.14));
        col += GOLD*stroke(sqrt(s.x)+sqrt(s.y),.46,aa);
    } else {
        vec2 q = vec2(.93*p.x-.37*p.y,.37*p.x+.93*p.y);
        float orbit = length(q*vec2(1.0,3.8));
        float bands = sin(21.0*q.y+2.0*q.x*q.x);
        col = mix(col, mix(GOLD,vec3(.69,.11,.08),.5+.48*bands),
                  1.0-smoothstep(.51-aa,.51+aa,r));
        if (q.y < 0.0 || r > .51) {
            col = mix(col, INK, stroke(orbit-.81,.135,aa));
            col += ICE*(stroke(orbit-.76,.047,aa)+stroke(orbit-.91,.019,aa));
        }
    }
    return col;
}

vec3 medallion(vec2 p, float kind, float aa, bool rose) {
    float r = length(p);
    float a = atan(p.y,p.x+.00001);
    float sector = a*12.0/TAU;
    float petal = abs(fract(sector+.5)-.5);
    float scallop = .81+.14*cos(petal*TAU);
    float core = rose ? .28 : .60;
    if (r < core) return icon(p/core, kind, aa/core);
    vec3 col = mix(vec3(.016,.09,.55),vec3(.49,.009,.085),step(.5,fract(sector*.5+.25)));
    col *= .52+.48*cos(petal*PI);
    if (r > scallop) col = vec3(.014,.019,.15);
    if (rose && r < .62) col = mix(vec3(.018,.28,.46),vec3(.24,.04,.5),petal*2.0);
    col *= 1.0-.95*stroke(petal-.5,.03,aa);
    float trim = min(abs(r-core-.018),min(abs(r-.986),abs(r-scallop)*.53));
    col += GOLD*stroke(trim,.012,aa);
    col += ICE*stroke(length(vec2(petal*.42,r-.80)),.033,aa);
    return col;
}

void fragment() {
    vec2 uv = vec2(world_pos.z, world_pos.y);
    float aa = clamp(length(fwidth(uv))*.42,.002,.048);
    vec3 col;
    if (abs(world_pos.z) > 47.0) {
        bool far_end = world_pos.z < 0.0;
        vec2 p = vec2(world_pos.x,world_pos.y-(far_end ? 21.5 : 20.0));
        col = medallion(p*.25, far_end ? 0.0 : 1.0, aa*.25, true);
    } else {
        float bay = floor(uv.x/9.0);
        vec2 p = vec2(uv.x-9.0*(bay+.5), uv.y-6.57);
        vec2 q = vec2(p.x+p.y,p.x-p.y)*2.65;
        float seed = hash21(floor(q)+bay*17.0);
        vec2 tile = abs(fract(q)-.5);
        col = mix(vec3(.012,.026,.18),vec3(.12,.026,.38),seed);
        if (seed>.83) col = vec3(.015,.23,.39);
        col *= 1.0-.93*stroke(max(tile.x,tile.y)-.5,.047,aa*2.0);
        // Ruby borders, brass beading and small stars above and below each seal.
        float edge = min(1.7-abs(p.x),p.y+2.97);
        if (edge < .26) {
            col = vec3(.48,.008,.045)*(.4+seed);
            col += GOLD*stroke(abs(edge-.16)-.094,.018,aa);
        }
        vec2 star = abs(vec2(p.x,abs(p.y)-2.07));
        col += GOLD*stroke(sqrt(star.x)+sqrt(star.y*.68),.61,aa);
        if (length(p)<1.38) col = medallion(p/1.38,mod(bay,3.0),aa/1.38,false);
        vec2 eye = vec2(p.x,uv.y-9.806);
        if (length(eye)<.57) col = icon(eye/.57,0.0,aa/.57);
    }
    // Small irregularities in the glass soften the uniform emission.
    float ripple = sin(uv.x*31.0+sin(uv.y*17.0))*sin(uv.y*36.0);
    ALBEDO = col*energy*(1.0+.065*ripple);
}
