shader_type sky;
uniform sampler2D clouds : filter_linear_mipmap, repeat_enable;
global uniform float sky_time;

void sky() {
    float h = max(0.0, EYEDIR.y);
    vec3 zenith = vec3(.037,.193,.446);
    vec3 air = mix(vec3(.626,.809,1.031),zenith,1.0-exp(-h*4.6));
    // The horizon panorama only covers low elevations. Hide it fully before
    // the pole and project high cirrus onto a continuous dome overhead.
    vec2 dome = EYEDIR.xz / (h + .38);
    vec2 uv = vec2(.37,.73) + dome*vec2(.279,.668) - sky_time*vec2(.00033,.00016);
    float cirrus = textureLod(clouds,uv,.35).b * smoothstep(.28,.65,h);
    vec2 mask = vec2(0.);
    if (h < .76) {
        float azimuth = atan(EYEDIR.x,-EYEDIR.z)/TAU+.5+sky_time*.00024;
        float altitude = asin(h)*1.12;
        mask = textureLod(clouds,vec2(azimuth,altitude),.2).rg;
        mask *= smoothstep(0.,.16,h)*(1.-smoothstep(.64,.94,altitude));
    }
    float sun = max(dot(EYEDIR,normalize(vec3(-.86,.67,.40))),0.);
    air += vec3(.41,.34,.23)*pow(sun,8.);
    air = mix(air,vec3(1),cirrus*.52);
    vec3 billows = vec3(.297,.406,.567)*mask.r+vec3(1.43,1.19,.902)*mask.g;
    COLOR = air*(1.-mask.r)+billows;
    COLOR += vec3(1.,.91,.54)*(pow(sun,280.)*.79+smoothstep(.99946,.99954,sun)*6.);
}
