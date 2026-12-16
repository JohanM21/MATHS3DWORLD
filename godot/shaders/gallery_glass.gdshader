shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

// Keep the skyline clear at eye level. Reflections strengthen along the edges.
void fragment() {
    vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
    float rim = pow(1.0 - abs(dot(n, VIEW)), 3.0);
    vec3 r = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, n);
    float strip = smoothstep(0.94, 1.0, cos(r.y * 17.0 + r.z * 2.0));
    vec3 tint = mix(vec3(0.04,0.42,0.63), vec3(0.39,0.14,0.83), r.z * 0.5 + 0.5);
    ALBEDO = tint + strip * vec3(0.34,0.6,0.76);
    ALPHA = 0.055 + rim * (0.23 + strip * 0.32);
}
