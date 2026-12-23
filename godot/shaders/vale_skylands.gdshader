shader_type spatial;
render_mode specular_disabled, diffuse_lambert, cull_disabled;
// Vertex alpha: .25 light, .55 water, .8 leaves, 1 stone, turf and masonry.
uniform sampler2D granite : filter_linear_mipmap,repeat_enable;
uniform sampler2D pigment : filter_linear_mipmap,repeat_enable;
global uniform float sky_time;
global uniform float vale_night;
global uniform float vale_dusk;
varying vec3 pos;
varying vec3 wn;

void vertex() {
    pos = VERTEX;
    wn = NORMAL;
    // Leaf clouds breathe with the wind.
    if (COLOR.a > .7 && COLOR.a < .9)
        VERTEX += vec3(.6,.2,.4) * sin(sky_time * 1.1 + pos.x * .09 + pos.z * .07 + pos.y * .05);
}

void fragment() {
    vec3 col = COLOR.rgb;
    vec3 n = normalize(wn);
    if (!FRONT_FACING) { NORMAL = -NORMAL; }
    float rim = pow(1. - clamp(dot(NORMAL, VIEW), 0., 1.), 3.);
    vec3 grain = texture(pigment, (pos.xz + pos.y * vec2(.6, .8)) * .021).rgb;
    if (COLOR.a < .4) {
        EMISSION = col * (1.25 + 1.5 * vale_night) * (.85 + .15 * sin(sky_time * 1.7 + pos.y * .2));
    } else if (COLOR.a < .7) {
        // Threads of white foam race down the sheets and fray into spray.
        float a = atan(pos.x, pos.z) * 9.;
        float foam = texture(pigment, vec2(a * .31, pos.y * .013 + sky_time * .23)).b * .6
            + texture(pigment, vec2(a * .83, pos.y * .029 + sky_time * .41)).r * .5;
        float spray = smoothstep(-20., -95., pos.y);
        if (foam < .38 * spray + .10) discard;
        col = mix(col, vec3(.90, .98, 1.), smoothstep(.45, .74, foam));
        EMISSION = col * mix(.34, .55, vale_night);
    } else if (COLOR.a < .9) {
        // Clusters of blossom: speckled light, glowing edges against the sun.
        float leaf = texture(pigment, pos.xy * .055 + pos.zz * .037).b * .6 + grain.r * .5;
        col *= .78 + .95 * smoothstep(.28, .74, leaf);
        EMISSION = col * (.13 + .42 * rim + .45 * vale_night * leaf);
    } else {
        vec3 w = pow(abs(n), vec3(4.));
        w /= w.x + w.y + w.z;
        vec3 q = pos * .045;
        float rock = dot(w, vec3(texture(granite, q.zy).r, texture(granite, q.xz).r, texture(granite, q.xy).r));
        col *= .56 + .74 * rock + .30 * (grain.b - .5);
        EMISSION = col * (.11 + .08 * rim);
    }
    ALBEDO = col;
}
