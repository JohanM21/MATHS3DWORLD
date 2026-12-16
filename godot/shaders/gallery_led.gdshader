shader_type spatial;
render_mode unshaded;
varying vec3 lane;

void vertex() {
    // Each batched segment stores its distance, side and height in tunnel space.
    lane = INSTANCE_CUSTOM.xyz;
    lane.x += VERTEX.x * length(MODEL_MATRIX[0].xyz);
}

void fragment() {
    vec3 hue = mix(vec3(0.008,0.68,1.0),vec3(0.59,0.025,1.0),lane.y);
    // A passing streak lights each arch from the deck up to its crown.
    float d = mod(lane.x + lane.z*0.42 - TIME*6.0 + 9.0,18.0)-9.0;
    float trail = exp2(-abs(d) * (d > 0.0 ? 5.0 : 0.85));
    float core = exp2(-14.0*d*d);
    ALBEDO = hue * (0.84 + 4.0*trail) + vec3(1.6,2.0,2.2)*core;
}
