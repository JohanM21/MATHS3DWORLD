shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
global uniform float vale_night; // 0 day, 1 night (vale_enchantment.gd)
uniform sampler2D noise_map : repeat_enable, filter_linear_mipmap;
uniform bool glint = false;

void vertex() {
    if (glint) {
        MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
    } else {
        VERTEX.y += 109.0 * smoothstep(.16, .86, length(UV-.5)*2.0);
    }
}

void fragment() {
    vec2 p = (UV-.5)*2.0;
    float r = length(p);
    if (glint) {
        float ray = min(abs(p.x-p.y),abs(p.x+p.y));
        float flare = exp(-ray*128.0)*(1.0-smoothstep(.0,.96,r)) + exp(-r*13.0);
        ALBEDO = vec3(7.0,5.3,3.8);
        ALPHA = clamp(flare * (.8+.17*sin(TIME*1.6)),0.0,1.0);
    } else {
        float twist = r*3.0 - TIME*.018;
        vec2 q = mat2(vec2(cos(twist),sin(twist)),vec2(-sin(twist),cos(twist))) * p;
        float n = texture(noise_map,q*.62).r*.64 + texture(noise_map,q*2.7).g*.36;
        float d = r + .19*(n-.5);
        float spiral = sin(d*33.0 + 2.0*atan(p.y,p.x) - TIME*.065);
        float billows = smoothstep(.18,.85,n+.24*spiral);
        vec3 dusk = mix(vec3(.18,.055,.48),vec3(2.5,.41,.69),billows);
        ALBEDO = mix(dusk,vec3(3.2,2.4,1.8),1.0-smoothstep(.19,.41,d)+.23*billows);
        ALBEDO *= mix(1.0,.34,vale_night);
        ALPHA = (1.0-smoothstep(.55,.98,d)) * (.46+.54*billows) * smoothstep(.12,.23,r);
    }
}
