shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform int finish = 0;
varying vec3 world;
varying vec3 wn;
varying flat float dye;

void vertex() {
    world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    wn = MODEL_NORMAL_MATRIX * NORMAL;
    dye = fract(dot(MODEL_MATRIX[3].xz, vec2(.127, .213)));
}

void fragment() {
    vec3 n = normalize(wn);
    float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
    float grain = fract(52.982 * fract(dot(floor(world * 65.), vec3(.06711,.00584,.032))));
    float key = max(0., dot(n, normalize(vec3(-.6,.72,-.45))));
    // Parian marble stays nearly white across skin and carved drapery.
    vec3 stone = vec3(1.,.987,.955);
    if (finish == 1) {
        stone = mix(vec3(.085,.29,.34),vec3(.32,.23,.49), dye);
    } else if (finish == 2) {
        stone = vec3(.046,.044,.085);
    }
    ALBEDO = stone * (.93 + .07 * grain);
    ROUGHNESS = finish == 2 ? .29 : .58;
    EMISSION = stone * (.095 + .48 * key + .065 * n.y)
             + vec3(.22,.34,.54) * rim * .36;
    if (finish == 4) {
        // The firebearer mesh carries baked contact shadows in the curls and folds.
        float cavity = smoothstep(.06,1.0,COLOR.r);
        float sun = max(dot(n,normalize(vec3(-.42,.84,.35))),0.);
        float veins = sin(world.y*8. + world.x*3. + sin(world.z*5.) + grain*.4);
        // Neutral skylight keeps white marble legible in the violet stairwell.
        vec3 marble = vec3(1.,.987,.955) * (.98 + .02*grain + .012*veins);
        float bounce = smoothstep(-.8,.65,n.y);
        ALBEDO = marble * mix(.18,.54,cavity);
        EMISSION = marble * (.21 + .26*bounce + .84*sun + .19*rim) * mix(.15,1.,cavity);
        ROUGHNESS = .41;
    }
    if (finish == 3) {
        vec3 r = reflect(-VIEW,NORMAL);
        float band = pow(max(0.,1. - abs(r.y - .24)), 9.);
        METALLIC = .76;
        ROUGHNESS = .24;
        ALBEDO = vec3(.96,.54,.16);
        EMISSION = ALBEDO * (.32 + key * .53 + 1.8 * band + rim);
    }
    // The colonnade is outside the shaft. Preserve a little cool reflected light.
    if (world.y > 34. && abs(world.x)<21. && abs(world.z-6.)<39.) {
        EMISSION = ALBEDO * vec3(.046,.058,.094) * (.8+.5*n.y+.6*rim);
        if (finish == 4) {
            EMISSION *= 1.65;
        }
        ALBEDO *= .14;
    }
}
