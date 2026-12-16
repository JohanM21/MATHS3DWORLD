shader_type spatial;
render_mode unshaded;
uniform float direction = 1.0;
uniform float progress = 0.0;
varying vec3 pos;

void vertex() {
    pos = VERTEX;
}

float line(float d, float w) {
    float a = max(0.002, fwidth(d)*0.55);
    return 1.0-smoothstep(w-a,w+a,abs(d));
}

void fragment() {
    vec2 p = pos.xz;
    float r = length(p);
    float turn = atan(p.y,p.x+0.00001)/TAU;
    vec3 cyan = vec3(0.005,0.83,1.0);
    vec3 pink = vec3(0.86,0.014,0.48);
    vec3 tint = mix(cyan,pink,smoothstep(-1.6,1.6,p.y));
    float sweep = fract(turn*3.0 - TIME*0.36*direction);
    float ticks = step(0.22,fract(turn*64.0));
    float rim = max(abs(p.x)-3.72,abs(p.y)-2.73);
    vec3 c = vec3(0.012,0.024,0.055);
    // Concentric rotor, charge gauge and split illuminated perimeter.
    c += tint*(line(rim,0.035)*2.0 + line(rim+0.13,0.012) + 0.3*exp2(-7.0*abs(rim)));
    c += tint*(line(r-2.37,0.025)+line(r-1.76,0.02)+0.28*exp2(-4.0*abs(r-2.0)));
    c += tint*line(r-1.94,0.074)*(0.12+3.0*pow(sweep,4.0));
    c += mix(tint*0.35,vec3(1.6,2.4,2.8),step(fract(turn+0.5),progress))*ticks*line(r-2.18,0.105);
    float a = p.x*direction+abs(p.y)*0.85;
    float arrows = line(a-0.98,0.105)+line(a-0.43,0.085)+line(a+0.12,0.06);
    c += (tint+vec3(0.23))*arrows*(1.0-smoothstep(0.94,1.02,abs(p.y)))*(1.6+0.7*cos(TIME*4.0-a*2.0));
    float bars = line(abs(p.x)-3.23,0.19)*line(abs(p.y)-1.9,0.55);
    c += tint*bars*step(0.5,fract(6.0*p.y+abs(p.x)*4.0));
    ALBEDO = c;
}
