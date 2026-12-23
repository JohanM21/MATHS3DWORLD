shader_type spatial;
render_mode cull_disabled,unshaded;
global uniform float vale_night;
varying float light;

void vertex() {
    vec4 flock=INSTANCE_CUSTOM;
    float t=TIME;
    float radius=112.+flock.x;
    float angle=t*.088+MODEL_MATRIX[3].x*.051-flock.y/radius;
    vec2 radial=vec2(cos(angle),sin(angle));
    vec2 forward=vec2(-radial.y,radial.x);
    vec3 bird=VERTEX;
    float beat=t*10.8+flock.w;
    float flap=smoothstep(-.4,.48,sin(t*1.23+flock.w));
    // Upstroke bends the wrist after the inner wing has begun to lift.
    float wing=abs(bird.x);
    float inner=.59*flap*sin(beat);
    float outer=.72*flap*sin(beat-.86);
    float reach=min(.74,wing)*cos(inner)+max(.0,wing-.74)*cos(outer);
    bird.y+=min(.74,wing)*sin(inner)+max(.0,wing-.74)*sin(outer)+bird.x*.12;
    bird.x=sign(bird.x)*reach;
    light=.16+.62*smoothstep(-.58,.65,inner)*step(.25,wing);
    float fade=1.-smoothstep(600.,800.,distance(CAMERA_POSITION_WORLD,MODEL_MATRIX[3].xyz));
    bird*=fade*(1.-smoothstep(.46,.79,vale_night));
    VERTEX.xz=radial*(radius+bird.x)-forward*bird.z;
    VERTEX.y=bird.y+flock.z+9.*sin(angle*2.)+.54*sin(t*1.45+flock.w);
}
void fragment() {
    ALBEDO=vec3(.11,.14,.18)*light;
}
