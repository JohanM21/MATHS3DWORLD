shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
varying vec3 p;
varying vec3 n;
uniform bool reactor = false;
void vertex(){
    p = VERTEX;
    n = NORMAL;
}
void fragment(){
    float r = length(p.xz);
    vec3 normal = normalize(n);
    vec3 eye = normalize((INV_VIEW_MATRIX * vec4(VIEW,0.)).xyz);
    normal *= dot(normal,eye)<0. ? -1. : 1.;
    float rim = pow(1.-clamp(dot(normal,eye),0.,1.),3.);
    vec3 c;
    if(reactor && COLOR.a>.5 && COLOR.a<.8){
        // Helical filaments flow around the torus and wrap its minor axis.
        float a = atan(p.z,p.x);
        float b = atan(p.y,r-3.79);
        float t = TIME + MODEL_MATRIX[3].x*.16 + MODEL_MATRIX[3].z*.32;
        float wave = b*5.+a*8.-t*2.+.72*sin(7.*a+t)+.43*sin(3.*b-11.*a+t);
        float strand = pow(.5+.5*cos(wave),7.);
        float arc = pow(.5+.5*sin(3.*wave+sin(a*16.-t)),12.);
        c = mix(vec3(.001,.048,.026),vec3(.016,.55,.18),.5+.5*sin(2.*b+5.*a-t));
        c += vec3(.19,1.2,.54)*(strand+.55*arc+rim);
        c += vec3(.61,.8,.44)*pow(strand,4.);
    }else if(COLOR.a>.1){
        // Approximate the overhead softbox and repeated strip lights in reflection space.
        // Alpha distinguishes smoked glass from opaque paint and metal.
        vec3 ray = reflect(-eye,normal);
        float lens = 1.-step(.5,COLOR.a);
        float paint = smoothstep(.55,.82,min(COLOR.r,COLOR.g));
        float rough = mix(.13,.043,max(lens,paint));
        float band = abs(ray.y-.52);
        float roof = 1.-smoothstep(.08,.08+rough,band);
        float bar = abs(fract(atan(ray.z,ray.x)*1.91)-.5);
        float strips = (1.-smoothstep(.018,.018+rough,bar))*smoothstep(-.48,.46,ray.y);
        vec3 env = vec3(.022,.035,.06)+vec3(.27,.35,.46)*smoothstep(.05,.95,ray.y);
        env += roof*vec3(.93,1.,1.15)*(.23+.77*abs(ray.z));
        env += strips*mix(vec3(.41,1.,.68),vec3(.93,1.,.94),smoothstep(-.4,.4,ray.x));
        env += vec3(.075,.6,.26)*(1.-smoothstep(.01,.085,abs(ray.y+.35)));
        float key = max(dot(normal,normalize(vec3(-.48,.79,.51))),0.);
        float ao = .45+.55*smoothstep(.42,1.9,r);
        vec3 diffuse = vec3(.15,.19,.26)+key*vec3(1.05,1.,.93);
        diffuse += .29*vec3(.52,.78,1.)*max(normal.z,0.);
        float composite = (1.-smoothstep(.055,.105,COLOR.r))*(1.-lens);
        float spec = mix(.21,.13,paint);
        spec = mix(spec,.021,composite);
        spec = mix(spec,.076,lens);
        float grain = fract(52.982*fract(dot(floor(p.xy*185.+p.z*81.),vec2(.06711,.00584))));
        c = mix(COLOR.rgb,vec3(.008,.012,.014),paint)*diffuse*ao*(1.-.84*lens);
        // Fade the twill below pixel size to limit shimmer on the walkway.
        vec2 weave = vec2(p.x+p.z,p.y)*25.;
        float detail = 1.-smoothstep(.12,.48,length(fwidth(weave)));
        float twill = sin(weave.x*3.14)*sin(weave.y*3.14);
        c *= 1.-composite*(.44+.24*detail*twill);
        c += env*mix(spec,.42-.33*composite,rim)*ao*(1.+(grain-.5)*.11);
        c += rim*vec3(.038,.061,.084);
        c *= .53+.47*smoothstep(-16.,4.,p.y);
        if(reactor){
            vec3 inward = normalize(vec3(p.x*3.79/max(r,.001),0.,p.z*3.79/max(r,.001))-p);
            float bounce = max(dot(normal,inward),0.);
            c += mix(vec3(.035,.44,.22),vec3(.14,.63,.24),smoothstep(-3.,3.,p.y))
                 * (.026+bounce*.64)*exp(-.38*abs(p.y));
        }else{
            c += vec3(.028,.135,.064)*max(normal.y,0.)*smoothstep(1.,7.,r);
            c += vec3(.018,.2,.08)*max(-normal.y,0.)*smoothstep(5.,22.,-p.y);
        }
        // The glTF stores occlusion above the reserved glass and plasma values.
        // Keep contact shading soft across broad ceramic panels.
        if(COLOR.a>.8) c *= mix(.18+.49*paint,1.,smoothstep(.81,1.,COLOR.a));
    }else if(COLOR.a<.1){
        c = (COLOR.b>.5 ? vec3(.14,1.,.44) : (COLOR.b>.15 ? vec3(.02,.85,.18) : COLOR.rgb))*(2.5+.6*sin(p.y*.7-TIME*2.));
    }
    ALBEDO = c;
}
