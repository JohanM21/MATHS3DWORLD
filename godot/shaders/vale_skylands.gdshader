shader_type spatial;
render_mode specular_disabled;

global uniform float sky_time;
varying float height;

void vertex() {
    height = VERTEX.y;
}

void fragment() {
    // Blender stores the crystal and water masks in vertex alpha.
    ALBEDO = COLOR.rgb;
    float flow = sin(height * .53 + sky_time * 4.0);
    float glow = (1.0 - COLOR.a) * (1.5 + .55 * flow);
    EMISSION = COLOR.rgb * (.12 + glow);
}
