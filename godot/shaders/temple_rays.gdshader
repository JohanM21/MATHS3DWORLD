shader_type spatial;
render_mode unshaded, blend_add, cull_front, depth_draw_never, depth_test_disabled, fog_disabled;
#include "res://shaders/temple_light.gdshaderinc"
uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
varying vec3 endpoint;

void vertex() {
    endpoint = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment() {
    // Clip the back face of the volume against opaque geometry, including the player.
    float depth = textureLod(scene_depth,SCREEN_UV,0.).r;
    vec4 hit = INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,depth,1.);
    vec3 ray = endpoint-CAMERA_POSITION_WORLD;
    float far_t = length(ray);
    ray /= far_t;
    vec3 bound = (vec3(2.,48.7,7.5)-sign(ray)*vec3(13.,14.35,13.)-CAMERA_POSITION_WORLD)/(ray+vec3(.000001));
    float start = max(0.,max(bound.x,max(bound.y,bound.z)));
    float span = min(far_t,length(hit.xyz)/max(.00001,hit.w))-start;
    if (span <= 0.) { discard; }
    float jitter = fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711,.00584))));
    float sum = 0.;
    for (int i=0;i<24;i++) {
        vec3 p = CAMERA_POSITION_WORLD + ray*(start+(float(i)+jitter)*span/24.);
        vec2 uv = roof_uv(p);
        float beam = textureLod(aperture,uv,2.1).r;
        // Fine suspended streaks remain fixed in the light as the camera moves.
        float streak = .5+.5*sin(dot(uv,vec2(33.,-19.)) + .53*sin(uv.y*18.));
        sum += beam*(.47+.31*streak*streak) * smoothstep(33.,62.,p.y);
    }
    float forward = max(0.,dot(ray,normalize(vec3(-.13,1.,-.095))));
    ALBEDO = vec3(1.,.83,.57)*sum*(span/24.)*(.041+.105*pow(forward,8.));
    ALPHA = 1.;
}
