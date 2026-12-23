shader_type spatial;
// Leaves of the world tree. COLOR.rgb = normal of the leaf cloud, COLOR.a = seed.
// UV.x 0-1 picks one of three sprays in branches.png, 2-3 marks a string of light
// and 4-5 the opaque heart of a cloud.
render_mode cull_disabled, diffuse_lambert, specular_disabled;
uniform sampler2D leaves : filter_linear_mipmap,repeat_disable;
global uniform float vale_night;
global uniform float vale_dusk;
global uniform float vale_stars;
varying vec3 pos;
varying vec3 crown;
void vertex() {
    pos=VERTEX;
    crown=normalize(COLOR.rgb*2.-1.+vec3(0.,.001,0.));
    float t=TIME*.62;
    float tip=UV.y;
    if(UV.x>1.5 && UV.x<3.5) {
        VERTEX.x+=tip*tip*4.6*sin(t+pos.y*.02+COLOR.a*9.);
        VERTEX.z+=tip*tip*3.1*cos(t*.8+COLOR.a*17.);
    } else {
        VERTEX+=vec3(1.,.25,.6)*(sin(t*1.3+pos.x*.05+pos.z*.04)*.8+tip*sin(t*3.1+COLOR.a*30.)*.55);
        NORMAL=crown;
    }
}
void fragment() {
    float awake=step(126.5,vale_stars);
    float seed=COLOR.a;
    if(UV.x>1.5 && UV.x<3.5) {
        // Beads of light slide down thin threads.
        float x=abs(fract(UV.x)-.5)*2.;
        float bead=fract(pos.y*.17+TIME*.11+seed*7.);
        float dot_shape=1.-smoothstep(.25,.5,length(vec2(x*.72,(bead-.5)*2.9)));
        if(max(dot_shape,step(x,.07))<.5) discard;
        vec3 hue=mix(vec3(.36,.95,1.),vec3(1.,.63,.95),seed);
        ALBEDO=hue*.4;
        EMISSION=mix(hue,vec3(1.,.8,.4),awake*.7)*(.38+2.5*vale_night)*mix(.3,1.,dot_shape);
    } else {
        // Sharper mips keep single leaves readable. The heart is plain shade.
        vec3 leaf=vec3(1.,.16,.2);
        if(UV.x<1.5) {
            leaf=texture(leaves,UV,-1.6).rgb;
            if(leaf.r<.4) discard;
        }
        // Opal foliage: deep teal shade, aqua boughs, lilac and rose crown.
        float height=smoothstep(110.,232.,pos.y+18.*(seed-.5));
        vec3 col=mix(vec3(.018,.17,.27),vec3(.10,.42,.58),smoothstep(-.5,.5,crown.y));
        col=mix(col,vec3(.56,.23,.68),height*smoothstep(-.35,.75,crown.y+.5*(seed-.5)));
        col=mix(col,vec3(.95,.42,.60),smoothstep(.55,1.,seed)*height);
        // Seven stars returned: the whole crown flowers in gold, tipped with rose.
        vec3 gilt=mix(vec3(.62,.16,.012),vec3(1.,.47,.05),smoothstep(-.5,.7,crown.y+.6*(seed-.5)));
        gilt=mix(gilt,vec3(1.,.27,.30),step(.86,seed)*height);
        col=mix(col,gilt,awake*.94);
        col*=.38+.95*leaf.g;
        col=mix(vec3(.13,.09,.14),col,smoothstep(.01,.10,leaf.b));
        col*=.6+.5*smoothstep(-.8,.7,crown.y);
        ALBEDO=col;
        // By night each cloud breathes slowly with its own inner light.
        float breath=.62+.38*sin(TIME*.55+pos.y*.035+pos.x*.022+seed*1.5);
        EMISSION=col*(.12+.10*vale_dusk+vale_night*(.75+1.25*pow(seed,3.))*breath*(1.+.8*awake));
        NORMAL=normalize((VIEW_MATRIX*vec4(crown,0.)).xyz);
    }
}
