shader_type spatial;
// Opaque facets keep the many overlapping strands cheap in the floor mirror.
uniform float brilliance = 1.0;
uniform bool gilded = false;
void fragment() {
    vec3 ray = reflect(-VIEW, NORMAL);
    vec3 world = mat3(INV_VIEW_MATRIX) * ray;
    float edge = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
    float flash = pow(abs(dot(world, normalize(vec3(0.7, 0.42, 0.57)))), 24.0);
    float band = pow(1.0 - abs(world.y), 5.0);
    vec3 champagne = vec3(1.0, 0.73, 0.39);
    ALBEDO = vec3(0.38, 0.31, 0.23);
    ROUGHNESS = 0.14;
    METALLIC = 0.35;
    EMISSION = brilliance * (champagne * (0.18 + 1.9 * band + edge * edge)
        + vec3(1.0, 0.94, 0.82) * 5.0 * flash);
    // Narrow reflections from the two luminous baskets on the turned metal.
    if (gilded) {
        ALBEDO = vec3(0.82, 0.49, 0.18);
        METALLIC = 0.86;
        ROUGHNESS = 0.23;
        float rings = pow(max(0.0, 1.0 - abs(abs(world.y) - 0.43)), 16.0);
        EMISSION = vec3(1.0, 0.57, 0.21) * (0.055 + 0.42 * band + 1.6 * rings)
            + champagne * flash * 2.0;
    }
}
