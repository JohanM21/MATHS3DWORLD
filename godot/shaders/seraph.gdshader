shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
uniform float hatch = 0.0;
uniform bool chamber = false;
varying vec3 p;
varying vec3 n;
void vertex(){
    p = VERTEX;
    n = NORMAL;
}
void fragment(){
    float r = length(p.xz);
    float dock = length(p.xz-vec2(0.,23.));
    if(chamber && dock<hatch) discard;
    vec3 normal = normalize(n);
    vec3 eye = normalize((INV_VIEW_MATRIX * vec4(VIEW,0.)).xyz);
    normal *= dot(normal,eye)<0. ? -1. : 1.;
    float rim = pow(1.-clamp(dot(normal,eye),0.,1.),3.);
    vec3 mint = vec3(.18,1.25,.62);
    vec3 emerald = vec3(.015,.91,.16);
    vec3 light = vec3(.17,.22,.19)+1.2*max(dot(normal,normalize(vec3(.4,.8,.55))),0.);
    light += mint*max(-normal.x,0.)*.65 + emerald*max(-normal.y,0.);
    vec3 c = COLOR.rgb * light + rim*mix(mint,emerald,smoothstep(-3.,3.,p.x))*.35;
    if(COLOR.a<.5){
        c = (COLOR.b>.5 ? mint : (COLOR.b>.15 ? emerald : COLOR.rgb))*(2.5+.6*sin(p.y*.7-TIME*2.));
    }else if(chamber && abs(p.y)<.005 && r>14.){
        float a = atan(p.z,p.x);
        float edge = min(abs(sin(a*48.))*r/48.,abs(fract(r/2.)-.5)*2.);
        c = vec3(.021,.038,.032)*(.28+.72*smoothstep(.01,.05,edge));
        // Flush cooling grates, fasteners and route lights leave the ring walkable.
        float lane = min(abs(r-17.8),abs(r-26.4));
        float sector = abs(fract(a*7.63944)-.5);
        float grate = (1.-smoothstep(.42,.46,lane))*smoothstep(.03,.07,sector);
        c *= 1.-grate*(.52+.39*cos(a*672.));
        c += vec3(.095,.14,.12)*(1.-smoothstep(.015,.05,abs(lane-.5)));
        c += mint*.52*(1.-smoothstep(.015,.055,abs(lane-.61)))*step(.39,sector);
        vec2 bolt = vec2((sector-.431)*r*.131,abs(fract(r*.5)-.5)*2.-.14);
        c *= .24+.76*smoothstep(.036,.065,length(bolt));
        // Broad reflections beneath alternating instrument banks.
        float bank = .5+.5*cos(8.*a-.262);
        c += mix(mint,emerald,bank)*(.025+.095*pow(bank,6.))*smoothstep(17.,30.,r);
        c += emerald*.15*exp(-abs(r-15.6)) + mint*.1*exp(-abs(r-29.));
        c += mint*(1.-smoothstep(.035,.09,abs(dock-6.1)));
        c += mint*.22*exp(-abs(dock-6.1)*2.);
    }
    if(chamber && (p.y > 1.4 || p.y < -.5)){
        float bay = .5+.5*cos(8.*atan(p.z,p.x)-.262);
        c *= COLOR.a<.5 ? .33 : .24;
        if(COLOR.a>.5){
            vec3 tint = mix(mint,emerald,bay);
            c += tint*(.008+.062*rim)*smoothstep(23.,29.,r);
            c += tint*.058*exp(-abs(p.y-8.5)*.51)*smoothstep(25.,29.,r);
            // Narrow reflected work lights sweep over the metal as the camera moves.
            vec3 ray = reflect(-eye,normal);
            float spec = pow(max(0.,1.-abs(ray.y-.36)),19.);
            c += (.15+tint)*spec*(.026+.24*COLOR.b);
            if(p.y<0.){
                c *= .38+.62*exp(p.y*.16);
                c += mint*.16*exp(-abs(p.y+28.3)*.51);
            }
        }
    }
    // Wall steel picks up soft work lights and a restrained reflection of the coils.
    if(chamber && r>25. && p.y>.09 && p.y<24.){
        float az = atan(p.z,p.x)-.032725;
        float sector = abs(fract(az*2.54648+.5)-.5);
        float lamp = exp(-abs(sector-.21)*9.) *
            (exp(-abs(p.y-3.68)*.78)+exp(-abs(p.y-14.16)*.59));
        if(COLOR.a<.5){
            c = COLOR.b>.5 ? vec3(.64,1.46,.96) : vec3(1.45,.42,.044);
        }else{
            vec3 ray = reflect(-eye,normal);
            float softbox = pow(max(0.,1.-abs(ray.y-.52)),8.);
            float strip_light = pow(max(0.,1.-abs(ray.y+.16)),29.);
            float brush = fract(52.982*fract(dot(floor(vec2(az*740.,p.y*400.)),vec2(.06711,.00584))));
            float wash = .19+.45*max(normal.y,0.)+.19*abs(normal.x)+lamp*1.72;
            vec3 metal = mix(COLOR.rgb,vec3(COLOR.g),.48);
            c = metal*wash*(.9+.2*brush);
            c += (softbox*.34+strip_light*.19+rim*.28)*(.04+metal)*vec3(.76,.96,.85);
            c += mix(mint,emerald,.5+.5*cos(az*4.))*(.012+rim*.057);
            // Use each bay's tangent plane for etched serial tags and access markings.
            float across = r*sin(sector*.392699);
            float face = r*cos(sector*.392699);
            float cabinet = mod(across+.9,1.8)-.9;
            if(face>29.19 && face<29.26 && across<4.38 && p.y<2.95){
                vec2 tag = vec2(cabinet+.29,p.y-2.22);
                if(abs(tag.x)<.22 && abs(tag.y)<.105){
                    float code = fract(sin(floor(tag.x*85.)+floor(across*0.56+.5))*423.4);
                    c = vec3(.022,.026,.032)+vec3(.39)*step(.45,code)*step(abs(tag.y),.067);
                }
                if(abs(cabinet)<.49 && abs(p.y-1.23)<.048){
                    c = mix(vec3(.015),vec3(.56,.23,.038),step(.52,fract((cabinet+p.y)*6.)));
                }
                c *= .72+.28*smoothstep(.0,.13,abs(p.y-1.84));
            }
            // Keep the rear casing in shadow behind the work lights.
            c *= .84-.54*smoothstep(29.48,30.5,face);
            c *= .48+.52*smoothstep(.0,.68,p.y);
        }
    }
    if(chamber && COLOR.a>.8 && abs(p.y)>.005){
        c *= mix(.21,1.,smoothstep(.81,1.,COLOR.a));
    }
    ALBEDO = c;
}
