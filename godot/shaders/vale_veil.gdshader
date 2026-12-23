shader_type spatial;
// Moving veils. mode 0: the film of light held by Cloudcrown's gate,
// 1: a river of petals through the sky of Roseweald (UV.x across, UV.y metres along).
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform int mode = 0;
uniform sampler2D pigment : filter_linear_mipmap,repeat_enable;
uniform float shift = 0.;
global uniform float vale_night;
varying float edge_on;
void vertex() {
    if(mode==1) {
        float t=TIME*.5+UV.y*.021+shift;
        VERTEX+=NORMAL*(5.*sin(t)+2.3*sin(t*2.3+UV.x*4.));
    }
}
void fragment() {
    if(mode==0) {
        vec2 q=UV*2.-1.;
        float r=length(q);
        float a=atan(q.y,q.x);
        float turn=TIME*.05;
        vec2 s=vec2(a/TAU+turn*.6+.35*log(r+.12),r*.42-turn);
        vec3 one=texture(pigment,s*vec2(1.,1.)).rgb;
        vec3 two=texture(pigment,vec2(a/TAU*2.-turn+.5*r,r*.3+turn)).rgb;
        float strand=pow(smoothstep(.30,.80,one.b*.6+two.r*.5),1.6);
        vec3 col=mix(vec3(.10,.75,.80),vec3(.62,.30,1.),smoothstep(.2,.9,r+.5*(two.g-.5)));
        col=mix(col,vec3(1.2,1.25,1.3),pow(1.-smoothstep(0.,.30,r),2.)*.8);
        ALBEDO=col*(.8+.9*strand);
        ALPHA=(1.-smoothstep(.97,1.,r))*(.16+.55*strand+.25*smoothstep(.72,1.,r));
    } else {
        // Two sheets of petals drift at their own pace, over a soft blush.
        float across=1.-abs(UV.x*2.-1.);
        float body=smoothstep(0.,.55,across);
        float solid=0.;
        vec3 col=vec3(0.);
        for(int i=0;i<2;i++) {
            float k=float(i);
            vec2 cell=vec2(UV.x*(8.+k*4.),UV.y*(.25+.09*k)-TIME*(1.7+.5*k)+shift*9.);
            vec2 id=floor(cell);
            vec3 rnd=fract(sin(vec3(dot(id,vec2(12.7,78.2)),dot(id,vec2(39.3,11.1)),dot(id,vec2(73.1,52.2)))+k*3.)*43758.5);
            vec2 f=fract(cell)-.5-(rnd.xy-.5)*.45;
            float spin=rnd.z*TAU+TIME*(rnd.x-.5)*3.;
            f=mat2(vec2(cos(spin),sin(spin)),vec2(-sin(spin),cos(spin)))*f;
            f.y*=1.7+1.3*sin(TIME*2.+rnd.y*30.);
            float leaf=1.-smoothstep(.21,.28,length(f)*(1.+.5*max(0.,f.x)));
            leaf*=step(1.-body*.85,rnd.y+.12);
            vec3 tint=mix(vec3(1.02,.22,.42),vec3(1.12,.66,.74),rnd.z);
            col=mix(col,tint*(.86+.24*rnd.x),leaf*(1.-solid));
            solid=max(solid,leaf);
        }
        float haze=body*body*(.12+.30*texture(pigment,vec2(UV.x*.6,UV.y*.006-TIME*.02+shift)).b);
        ALPHA=max(solid*.95,haze)*smoothstep(0.,60.,UV.y)*(1.-smoothstep(COLOR.r*4000.-160.,COLOR.r*4000.,UV.y));
        ALBEDO=mix(vec3(1.05,.55,.68),col,solid)*mix(1.,.55,vale_night)+vec3(.35,.12,.30)*vale_night*solid;
    }
}
