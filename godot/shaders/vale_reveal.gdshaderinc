// PERF / POP-IN: per-object distance fade for batched (MultiMesh) props.
// Godot's visibility range judges a whole batch by its centre, so a 120-900 m
// batch used to appear at once while you were already close. Each instance now
// fades on its OWN distance; the node's range is only a coarse, padded cull
// (see sunvale.gd `spread`). 0 = no limit, so shaders sharing this stay unchanged.
// Plain uniforms on cached material copies (sunvale.gd `reveal_material`):
// instance uniforms overflowed Godot's global buffer with thousands of tiles.
uniform float reveal_begin = 0.;
uniform float reveal_end = 0.;
// Eye of the main camera, set each frame by sunvale.gd. CAMERA_POSITION_WORLD
// would be the sun in the shadow pass and the mirror in the lake reflection.
global uniform vec3 vale_eye;

// 1 = fully present, 0 = gone. Fades over the last 12% of the range (>= 8 m).
float reveal_amount(vec3 anchor) {
    float d = distance(anchor.xz, vale_eye.xz);
    float a = 1.;
    if (reveal_end > 0.) {
        float band = max(8., reveal_end * .12);
        a *= 1. - smoothstep(reveal_end - band, reveal_end, d);
    }
    if (reveal_begin > 0.) {
        float band = max(8., reveal_begin * .12);
        a *= smoothstep(reveal_begin - band, reveal_begin, d);
    }
    return a;
}

// Screen-space threshold for dithered cut-outs. Near and far versions of the
// same tree use complementary tests, so the cross-fade never shows both or neither.
float reveal_dither(vec2 frag) {
    return fract(52.9829189 * fract(dot(floor(frag), vec2(.06711056, .00583715))));
}
