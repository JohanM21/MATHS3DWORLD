shader_type sky;
uniform sampler2D clouds : filter_linear_mipmap, repeat_enable;
uniform sampler2D pigment : filter_linear_mipmap, repeat_enable;
global uniform float sky_time;
// Set by vale_enchantment.gd. Global uniforms (not material ones) so a moving
// sun never marks the sky material dirty and re-renders its radiance map.
global uniform float vale_night;  // 0 day, 1 deep night
global uniform float vale_dusk;   // 1 at sunset / sunrise
global uniform vec3 vale_sun;     // unit vector toward the sun
global uniform float vale_stars;  // bit mask of the riddle circles awakened (0-127)

// REALM SKIES: palette of the realm the player stands in, blended by
// vale_realms.gd. Global uniforms again, so walking never re-renders radiance.
global uniform vec4 vale_zenith;  // rgb daytime top of the sky
global uniform vec4 vale_horizon; // rgb daytime horizon
global uniform vec4 vale_shade;   // rgb undersides of the clouds
global uniform vec4 vale_crest;   // rgb lit cloud tops
global uniform vec4 vale_omen;    // x aurora, y nebulae + day stars, z ash ceiling, w rainbow

const vec3 MOON = vec3(.4976,.4067,-.7661); // same as MOON in vale_enchantment.gd
// The lost constellation, on a plane tangent to the northern sky.
const vec3 NORTH = vec3(-.0372,.7071,-.7061);
const vec2 LOST[7] = {vec2(-.30,-.10),vec2(-.19,.07),vec2(-.07,-.045),vec2(.015,.15),vec2(.10,-.04),vec2(.225,.075),vec2(.32,-.09)};

float hash(vec3 p) {
    p=fract(p*vec3(.1031,.1030,.0973));
    p+=dot(p,p.yxz+33.33);
    return fract((p.x+p.y)*p.z);
}
vec3 star_layer(vec3 dir, float cells, float rarity) {
    vec3 p=dir*cells;
    vec3 id=floor(p);
    float seed=hash(id);
    if(seed<rarity) return vec3(0.);
    vec3 at=id+.3+.4*vec3(hash(id+7.),hash(id+19.),hash(id+43.));
    float d=length(p-at);
    float twinkle=.72+.28*sin(sky_time*(1.+3.*fract(seed*91.))+seed*400.);
    vec3 tint=mix(vec3(.62,.75,1.5),vec3(1.5,.93,.72),fract(seed*517.));
    return tint*(exp(-d*d*420.)*3.2+exp(-d*24.)*.5*fract(seed*37.))*twinkle*(1.-smoothstep(.2,.4,d));
}
// A great broken moon: one shard has slid away, a thin ring still holds it.
// Returns colour, and in alpha how much of the sky behind is covered.
vec4 moon(vec3 dir) {
    float facing=dot(dir,MOON);
    if(facing<.9) return vec4(0.);
    vec3 x=normalize(cross(MOON,vec3(0.,1.,0.)));
    vec3 y=cross(x,MOON);
    vec2 q=vec2(dot(dir,x),dot(dir,y))/(facing*.098);
    float r=length(q);
    vec3 col=vec3(.30,.38,.78)*exp(-1.25*max(0.,r-.9))*.42*smoothstep(.9,.95,facing);
    vec2 cut=normalize(vec2(.66,.75));
    vec2 edge=vec2(-cut.y,cut.x);
    float along=dot(q,edge);
    float jag=.36+.13*sin(along*7.3)+.06*sin(along*19.+1.)+.03*sin(along*43.);
    vec2 q2=q-cut*.27-edge*.07;
    float inner=(1.-smoothstep(.985,1.,r))*(1.-smoothstep(jag-.012,jag+.012,dot(q,cut)));
    float outer=(1.-smoothstep(.985,1.,length(q2)))*smoothstep(jag-.012,jag+.012,dot(q2,cut));
    vec2 s=outer>inner ? q2 : q;
    float body=max(inner,outer);
    if(body>0.) {
        float z=sqrt(max(0.,1.-dot(s,s)));
        vec2 uv=s/(.62+.38*z)*.19+.37;
        vec3 rock=textureLod(pigment,uv,0.).rgb;
        vec3 fine=textureLod(pigment,uv*3.7,0.).rgb;
        float light=smoothstep(-.35,.8,dot(vec3(s,z),normalize(vec3(-.72,.18,.55))));
        vec3 land=mix(vec3(.42,.47,.72),vec3(1.32,1.24,1.12),smoothstep(.3,.68,.62*rock.b+.38*fine.r));
        // Violet fire still burns along the wound.
        float wound=exp(-24.*abs(dot(s,cut)-jag));
        col=mix(col,land*(.045+1.02*light)+vec3(1.1,.42,1.7)*wound*.85,body);
    }
    // Rubble between the two halves.
    float rubble=0.;
    for(int i=0;i<9;i++) {
        float k=float(i);
        vec2 at=cut*(jag+.17+.05*sin(k*4.1))+edge*(k*.21-.8+.05*sin(sky_time*.05+k));
        float grit=.014+.017*fract(k*.37);
        rubble=max(rubble,1.-smoothstep(grit,grit+.01,length(q-at)));
    }
    rubble*=1.-body;
    col=mix(col,vec3(.62,.58,.80),rubble);
    body=max(body,rubble);
    // Ring: a flat ellipse passing in front of the lower half only.
    vec2 e=vec2(.946*q.x+.325*q.y,-.325*q.x+.946*q.y);
    float ring=length(vec2(e.x,e.y*5.2));
    float band=smoothstep(1.42,1.45,ring)*(1.-smoothstep(1.98,2.03,ring));
    band*=.38+.62*smoothstep(-.35,.5,sin(ring*47.)+.5*sin(ring*113.));
    band*=(e.y<0.) ? 1. : 1.-body;
    col=mix(col,vec3(1.18,.96,.82),band*.62);
    return vec4(col,max(body,band*.6));
}
vec3 lost_stars(vec3 dir) {
    float facing=dot(dir,NORTH);
    if(facing<.88) return vec3(0.);
    vec3 x=normalize(cross(NORTH,vec3(0.,1.,0.)));
    vec3 y=cross(x,NORTH);
    vec2 q=vec2(dot(dir,x),dot(dir,y))/facing;
    vec3 light=vec3(0.);
    int bits=int(vale_stars+.5);
    for(int i=0;i<7;i++) {
        bool lit=((bits>>i)&1)==1;
        vec2 d=q-LOST[i];
        float r=length(d);
        float beat=.8+.2*sin(sky_time*1.3+float(i)*2.);
        if(lit) {
            float ray=exp(-abs(d.x)*420.)*exp(-abs(d.y)*46.)+exp(-abs(d.y)*420.)*exp(-abs(d.x)*46.);
            light+=(vec3(1.6,1.25,.7)*(exp(-r*190.)*3.+ray)+vec3(.8,.5,1.)*exp(-r*34.)*.3)*beat;
            if(i<6 && ((bits>>(i+1))&1)==1) {
                vec2 b=LOST[i+1]-LOST[i];
                float t=clamp(dot(d,b)/dot(b,b),0.,1.);
                light+=vec3(.7,.6,1.)*exp(-length(d-b*t)*900.)*.5;
            }
        } else {
            // An empty setting waits where each star used to be.
            light+=vec3(.24,.24,.42)*exp(-abs(r-.006)*1300.)*vale_night*beat;
        }
    }
    return light*mix(.35,1.,vale_night);
}
// Prism Hollow: folded veils of gas, warped twice so they never look tiled.
vec4 nebula(vec3 dir, float h) {
    vec2 p=dir.xz/(h+.55);
    vec3 fold=textureLod(pigment,p*.075+vec2(sky_time*.0005,.3),3.).rgb;
    vec3 gas=textureLod(pigment,p*.12+(fold.rb-.5)*.16,2.).rgb;
    vec3 wisp=textureLod(pigment,p*.37+(gas.gb-.5)*.10-vec2(0.,sky_time*.0008),0.).rgb;
    float body=smoothstep(.36,.80,gas.b*.50+fold.g*.36+wisp.r*.30);
    float edge=smoothstep(.10,.0,abs(body-.42))*smoothstep(.3,.7,wisp.g);
    vec3 tint=mix(vec3(.16,.32,1.05),vec3(1.05,.20,.78),smoothstep(.3,.72,fold.r+.25*(gas.r-.5)));
    tint=mix(tint,vec3(.16,.95,.92),smoothstep(.55,.8,gas.g)*.7);
    float up=smoothstep(.02,.26,h);
    return vec4((tint*body*(.35+.85*wisp.b)+vec3(1.1,.75,1.3)*edge*.12)*up,body*up);
}
// Curtains of light, shared by the night and by Cloudcrown's whole day.
vec3 aurora(vec3 dir, float h) {
    float sky_band=smoothstep(.03,.2,h)*(1.-smoothstep(.62,.95,h))*smoothstep(.45,-.55,dir.z);
    if(sky_band<=.001) return vec3(0.);
    vec3 veil=vec3(0.);
    for(int i=0;i<5;i++) {
        float k=float(i)/5.;
        vec2 p=dir.xz/(h+.24)*(1.+k*.26);
        float bend=textureLod(pigment,p*.045+vec2(sky_time*.0011,0.),2.).b;
        float line=abs(sin(p.y*1.35+p.x*.33+bend*8.+sky_time*.021));
        float streak=.55+.45*textureLod(pigment,vec2(p.x*.31+bend*.6,.2+sky_time*.0006),0.).r;
        veil+=mix(vec3(.05,.92,.62),vec3(.72,.22,1.),k)*pow(1.-line,7.)*streak*(1.-k*.7);
    }
    return veil*sky_band;
}
// Milky river, aurora and falling stars. Night only.
vec3 night_lights(vec3 dir, float h) {
    float river=dot(dir,normalize(vec3(.61,.38,.69)));
    float bank=exp(-river*river*13.);
    vec3 stars=(star_layer(dir,46.,.86)+star_layer(dir.zxy+.31,88.,.74)*.8)*(.7+1.5*bank);
    vec3 dust=textureLod(pigment,vec2(river*.9,dot(dir,normalize(vec3(-.75,0.,.66)))*.55),1.).rgb;
    vec3 glow=mix(vec3(.13,.17,.44),vec3(.46,.20,.46),dust.g)*bank*smoothstep(.22,.82,dust.b*.7+dust.r*.45);
    // Curtains of aurora to the north. They grow with every star returned.
    float awake=0.;
    int bits=int(vale_stars+.5);
    for(int i=0;i<7;i++) awake+=float((bits>>i)&1)/7.;
    // Cloudcrown draws its own, stronger curtain in sky(): never add both.
    if(vale_omen.x<.99) glow+=aurora(dir,h)*(.17+.34*awake)*(1.-vale_omen.x);
    // One falling star every eleven seconds, on a new path each time.
    float beat=floor(sky_time/11.);
    float t=(sky_time/11.-beat)*11.;
    if(t<1.1) {
        float a=hash(vec3(beat,3.,9.))*4.-2.;
        vec3 from=normalize(vec3(sin(a),.75,-cos(a)));
        vec3 to=normalize(from+vec3(.55*cos(a*7.),-.34,.4*sin(a*5.)));
        vec3 back=normalize(from-to);
        vec3 v=dir-normalize(mix(from,to,t/1.1));
        float along=clamp(dot(v,back),0.,.17);
        glow+=vec3(2.4,2.2,3.)*exp(-length(v-back*along)*560.)*(1.-along/.17)*sin(PI*t/1.1);
    }
    return stars*smoothstep(-.01,.16,h)*.9+glow;
}
void sky() {
    float h = max(0.0, EYEDIR.y);
    float day=1.-vale_night;
    float side=dot(normalize(EYEDIR.xz+vec2(.0001)),normalize(vale_sun.xz))*.5+.5;
    // Day, dusk and night gradients.
    vec3 air = mix(vale_horizon.rgb,vale_zenith.rgb,1.0-exp(-h*6.9));
    vec3 ember=mix(vec3(.86,.43,.52),vec3(1.62,.66,.24),side*side);
    vec3 dusk=mix(ember,vec3(.52,.24,.55),smoothstep(0.,.26,h));
    dusk=mix(dusk,vec3(.085,.10,.33),smoothstep(.13,.74,h));
    vec3 dark=mix(vec3(.088,.105,.27),vec3(.0085,.011,.05),1.-exp(-h*3.7));
    dark+=vec3(.10,.035,.12)*exp(-h*9.);
    dark+=vale_horizon.rgb*exp(-h*7.)*.10*max(vale_omen.y,vale_omen.z);
    air=mix(air,dusk,vale_dusk);
    air=mix(air,dark,vale_night);

    // Omens colour the open sky, behind the moon and the clouds.
    float low=1.-.6*vale_dusk;
    if(vale_omen.x>.01) air+=aurora(EYEDIR,h)*vale_omen.x*mix(1.25,.95,vale_night)*low;
    if(vale_omen.y>.01) {
        vec4 gas=nebula(EYEDIR,h);
        air=air*(1.-.35*gas.a*vale_omen.y)+gas.rgb*vale_omen.y*mix(.62,.42,vale_night);
        if(day>.02) air+=star_layer(EYEDIR,60.,.80)*vale_omen.y*day*smoothstep(.03,.3,h)*.75;
    }
    if(vale_omen.w>.01 && day>.02) {
        // A rainbow opposite the sun, lifted so its feet stand on the valley.
        vec3 axis=normalize(vec3(-vale_sun.x,-.16,-vale_sun.z));
        float arc=acos(clamp(dot(EYEDIR,axis),-1.,1.));
        float t=(arc-.60)/.052;
        if(t>-1. && t<2.) {
            vec3 hue=clamp(vec3(1.3-2.6*abs(t-.95),1.25-2.6*abs(t-.55),1.25-2.6*abs(t-.12)),0.,1.);
            air+=hue*.21*vale_omen.w*day*(1.-.7*vale_dusk)*(1.-smoothstep(.12,.62,h))*smoothstep(0.,.05,h);
        }
    }

    vec4 disc=moon(EYEDIR);
    if(vale_night>.01) {
        air+=(night_lights(EYEDIR,h)+disc.rgb)*vale_night*(1.-disc.a);
    }
    // The moon hangs pale in the blue by day.
    vec3 face=disc.rgb*mix(vec3(.72,.86,1.),vec3(1.),vale_night);
    air=mix(air,face,disc.a*mix(.30,1.,vale_night));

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
    // Thinner banks at night, so the stars and the moon show through.
    mask*=mix(1.,.62,vale_night);
    float sun = max(dot(EYEDIR,vale_sun),0.);
    air += mix(vec3(.41,.34,.23),vec3(.88,.32,.10),vale_dusk)*pow(sun,8.)*day;
    vec3 wisps=mix(vale_crest.rgb*vec3(.70,.84,1.10),vec3(1.25,.47,.42),vale_dusk);
    air = mix(air,mix(wisps,vec3(.10,.12,.27),vale_night),cirrus*mix(.52,.34,vale_night));
    vec3 shade=mix(vale_shade.rgb,vec3(.27,.12,.31),vale_dusk);
    vec3 crest=mix(vale_crest.rgb,mix(vec3(.80,.29,.40),vec3(1.62,.52,.15),side),vale_dusk);
    // Moonlit rims on the side of the clouds that faces the broken moon.
    float near_moon=pow(max(dot(EYEDIR,MOON),0.),5.);
    shade=mix(shade,vec3(.026,.032,.084),vale_night);
    crest=mix(crest,vec3(.10,.125,.27)+vec3(.30,.31,.42)*near_moon,vale_night);
    // Keep detail in sunlit cloud tops, with cooler, denser lower edges.
    float fill=clamp(mask.g/max(.001,mask.r),0.,1.);
    float relief=mix(mask.g,mask.r*fill*fill,day*.56);
    vec3 billows = shade*mask.r+crest*relief;
    // Silver lining: thin cloud edges burn where they cross the sun's glow.
    float thin=mask.r*(1.-mask.r)*4.;
    billows+=mix(vec3(1.25,.98,.60),vec3(1.7,.55,.2),vale_dusk)*thin*(pow(sun,14.)*.95+pow(sun,3.)*.13)*day;
    COLOR = air*(1.-mask.r)+billows;
    if(vale_omen.z>.01) {
        // Emberfall: a rolling ceiling of ash, lit red from the crater below.
        vec2 q=EYEDIR.xz/(h+.16);
        vec3 roll=textureLod(pigment,q*.040+vec2(.0016,.0009)*sky_time,3.).rgb;
        vec3 curl=textureLod(pigment,q*.13+(roll.rg-.5)*.16-vec2(.0021,0.)*sky_time,1.).rgb;
        float ash=smoothstep(.34,.74,roll.b*.66+curl.r*.44)*smoothstep(.015,.17,h);
        float seam=smoothstep(.30,.0,abs(ash-.55))*smoothstep(.45,.80,curl.g);
        vec3 soot=mix(vec3(.052,.030,.040),vec3(.30,.105,.075),curl.b)*mix(1.,.33,vale_night);
        soot+=vec3(1.5,.27,.045)*seam*(.30+.7*exp(-h*3.));
        COLOR=mix(COLOR,soot,ash*.86*vale_omen.z);
    }
    COLOR += mix(vec3(1.,.91,.54),vec3(1.5,.62,.22),vale_dusk)*(pow(sun,280.)*.79+smoothstep(.99946,.99954,sun)*6.)*day;
    COLOR += lost_stars(EYEDIR)*(1.-mask.r*.8);
}
