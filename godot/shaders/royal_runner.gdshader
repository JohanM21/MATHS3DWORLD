// Persian-style floral repeat, measured along the fabric over each tread and riser.
shader_type spatial;
varying vec3 pos;

void vertex() {
    pos = VERTEX;
}

float thread(float d, float w, float aa) {
    return 1.0-smoothstep(w-aa,w+aa,abs(d));
}

float rosette(vec2 p, float aa) {
    float a = atan(p.y,p.x+.00001);
    float r = length(p);
    float lobe = cos(a*8.0);
    float edge = .68+.18*lobe;
    float rim = thread(r-edge,.027,aa);
    float petals = thread(r-.42-.19*lobe,.038,aa);
    return max(rim,max(petals,thread(r-.16,.045,aa)));
}

void fragment() {
    float x = abs(pos.x - (pos.x>5.0 ? 10.0 : 0.0));
    float y = pos.y + (pos.x>5.0 ? pos.z : -pos.z);
    // Rotate the embroidery on the crosswise landing at the turn.
    if (-pos.z>88.455) {
        x = abs(pos.z+90.2);
        y = pos.x;
    }
    float aa = clamp(length(fwidth(pos))*.47,.002,.055);
    vec3 silk = vec3(.48,.006,.029);
    vec3 garnet = vec3(.16,.002,.016);
    vec3 gold = vec3(.96,.55,.16);
    float t = mod(y+1.2,2.4)-1.2;
    vec2 p = vec2(x,t);
    float d = x+.74*abs(t);
    vec3 dye = mix(garnet,silk,smoothstep(.72,.88,d));
    float braid = thread(d-.81,.015,aa)+thread(d-.91,.009,aa);
    float motif = rosette(p*vec2(1.7,1.36),aa*1.6);
    float vine = thread(x-.91-.115*cos(t*TAU/1.2),.016,aa);
    float bud = rosette(vec2(x-.88,abs(t)-.6)*4.3,aa*4.3);
    float ink = max(max(motif,braid),max(vine,bud));
    if (x>1.085) {
        dye = x<1.46 ? vec3(.067,.009,.025) : garnet;
        vec2 flower = vec2(x-1.275,mod(y,.48)-.24);
        ink = max(rosette(flower*5.8,aa*5.8),thread(abs(x-1.275)-.17,.017,aa));
        ink = max(ink,thread(abs(x-1.59)-.101,.012,aa));
    }
    float fade = 1.0-smoothstep(.015,.055,aa);
    vec3 cloth = mix(dye,gold,clamp(ink,0.0,1.0)*(.23+.56*fade));
    ALBEDO = cloth;
    ROUGHNESS = .87;
    EMISSION = cloth*.37;
}
