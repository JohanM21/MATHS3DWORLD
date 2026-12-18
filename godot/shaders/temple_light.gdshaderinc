uniform sampler2D aperture : filter_linear_mipmap, repeat_disable;

// Project along a single slant from the roof down to the paving.
vec2 roof_uv(vec3 p) {
    return (p.xz - vec2(0.,6.) - (63.05-p.y)*vec2(.13,.095))/20.8 + .5;
}

float roof_light(vec3 p) {
    vec2 uv = roof_uv(p);
    vec2 edge = abs(uv-.5);
    return textureLod(aperture,uv,clamp((63.05-p.y)*.105,0.,3.)).r
        * (1.-smoothstep(.48,.5,max(edge.x,edge.y)));
}
