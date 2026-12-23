shader_type spatial;
render_mode unshaded, fog_disabled;
global uniform float vale_night; // 0 day, 1 night (vale_enchantment.gd)
global uniform float vale_dusk;
varying vec3 local_pos;

void vertex() {
    local_pos = VERTEX;
}

void fragment() {
    // Keep lavender shadows on the ivory even in the warm desert fog.
    vec3 n = mat3(INV_VIEW_MATRIX) * NORMAL;
    float sun = smoothstep(-.32,.82,dot(n,normalize(vec3(-.86,.67,.40))));
    vec3 color = COLOR.rgb * mix(vec3(.39,.32,.56),vec3(1.7,1.34,.99),sun);
    color *= mix(vec3(1.0),vec3(1.12,.78,.74),vale_dusk);
    color *= mix(vec3(1.0),vec3(.15,.19,.42),vale_night);
    float rim = pow(1.0-clamp(dot(NORMAL,VIEW),0.0,1.0),3.0);
    color += vec3(.54,.31,.17)*rim*mix(1.0,.3,vale_night);
    // A slow wave passes through the opals around the seal.
    float phase = TIME*1.3 + local_pos.y*.021 + local_pos.x*.027;
    color += COLOR.rgb * (1.0-COLOR.a) * (3.8+1.6*sin(phase));
    float haze = smoothstep(450.0,4050.0,length(VERTEX));
    ALBEDO = mix(color,mix(vec3(.85,.61,.56),vec3(.06,.075,.18),vale_night),haze*.8);
}
