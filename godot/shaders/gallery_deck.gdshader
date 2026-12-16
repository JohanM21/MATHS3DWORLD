shader_type spatial;
render_mode unshaded;
varying vec3 local_pos;
void vertex() {
    local_pos = VERTEX;
}

float stroke(float d, float half_width) {
    float aa = max(fwidth(d) * 0.55, 0.001);
    return 1.0 - smoothstep(half_width - aa, half_width + aa, abs(d));
}

void fragment() {
    float x = local_pos.x + 24.0;
    float z = abs(local_pos.z);
    vec3 hue = mix(vec3(0.005,0.68,1.0), vec3(0.65,0.035,1.0), smoothstep(-1.0,1.0,local_pos.z));
    // One wave every three rings, travelling from the stairs to the lookout.
    float phase = mod(x - TIME * 6.0 + 9.0, 18.0) - 9.0;
    float pulse = exp2(-phase * phase * 0.46);
    float bay = mod(x, 6.0) - 3.0;
    float fade = 1.0 - smoothstep(0.22, 1.2, fwidth(x));
    float seam = max(stroke(abs(bay)-2.96,0.012),stroke(z-1.42,0.015));
    vec3 color = vec3(0.009,0.016,0.044) + hue * (0.025 + 0.10 * seam * fade);
    // Three nested, clipped arrowheads with a brighter leading edge.
    float v = bay + 1.12 * z;
    float tip = stroke(v-1.36,0.15);
    float tails = stroke(v-0.77,0.095) + stroke(v-0.24,0.045);
    float cut = 1.0 - smoothstep(1.0,1.045,z);
    float halo = exp2(-3.0 * abs(v-1.1)) * (1.0-smoothstep(0.95,1.38,z));
    color += fade * (hue * (halo * 0.36 + cut * (tip + tails*0.52)) +
        vec3(0.35,0.7,1.0) * cut * tip * 0.38) * (0.85 + 2.8*pulse);
    // Angled circuit traces and a graduated bank of speed ticks on both sides.
    float offset = clamp(abs(bay)-1.65,0.0,0.42);
    float trace = z - 1.55 - offset;
    float ticks = stroke(mod(x - z*0.48,0.30)-0.15,0.055)
        * stroke(z-2.25,0.115) * (1.0-smoothstep(1.45,1.65,abs(bay)));
    float rails = stroke(trace,0.026) + stroke(trace-0.10,0.009)*0.55;
    color += hue * ((rails + ticks*0.63)*fade + 0.22*exp2(-5.0*abs(trace))
        + 0.21*smoothstep(2.15,2.95,z)) * (0.75 + 2.6*pulse);
    ALBEDO = color;
}
