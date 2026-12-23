shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;
#include "res://shaders/vale_wind.gdshaderinc"
#include "res://shaders/vale_reveal.gdshaderinc"
global uniform float vale_night; // 0 day, 1 night (vale_enchantment.gd)
uniform sampler2D pigment : filter_linear_mipmap,repeat_enable;
uniform sampler2D leaves : filter_linear_mipmap,repeat_disable;
uniform sampler2D woodland : filter_linear_mipmap,repeat_disable;
varying vec3 wp;
varying vec3 crown_normal;
varying float openness;
varying float tint;
varying float exposure;
varying flat float kind;
// Per-tree presence (vale_reveal): 1 shown, 0 hidden; dithered in fragment().
varying flat float reveal;
void vertex() {
    kind=floor(UV.x+.001);
    float size=length(MODEL_MATRIX[1].xyz);
    vec3 anchor=MODEL_MATRIX[3].xyz;
    wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    tint=fract(dot(anchor.xz,vec2(.2913,.718)));
    float height=max(0.,VERTEX.y);
    float wind=breeze(anchor.xz,TIME);
    float sway=wind*height*height*.00191;
    exposure=smoothstep(.8,11.,height);
    reveal=reveal_amount(anchor);
    if (kind>=12.) {
        // A camera-facing projection of the same branches replaces the full
        // tree in distant groves. Keep trunks vertical on pitched views.
        vec3 right=normalize(vec3(INV_VIEW_MATRIX[0].x,0.,INV_VIEW_MATRIX[0].z));
        VERTEX=inverse(mat3(MODEL_MATRIX))*(size*(right*(VERTEX.x+sway)+vec3(0.,height,0.)));
        NORMAL=vec3(0.,1.,0.);
    } else {
        if (kind>=6. && kind<=8.) {
            float tip=UV.y;
            sway+=tip*tip*(.067*sin(2.*wp.x+wp.z+TIME*4.8)+.153*breeze(wp.xz,TIME));
            VERTEX.y-=tip*.11*wind;
            // Shade both sides from the crown, so turning a twig edge-on
            // never flips a whole spray from sunlight to deep shadow.
            vec3 local=vec3(VERTEX.x,1.8+tip*.61,VERTEX.z);
            crown_normal=MODELVIEW_NORMAL_MATRIX*normalize(local);
            float reach=length(VERTEX.xz);
            float outer=smoothstep(.8,5.1,reach+max(0.,height-6.)*.87);
            openness=.54+.38*outer+.18*tip;
        }
        VERTEX+=transpose(mat3(MODEL_MATRIX))*vec3(1.,0.,.31)*sway/size;
    }
    // PERF: a tree fully outside its own range collapses to a point (no pixels).
    if (reveal<=0.) VERTEX=vec3(0.);
}
void fragment() {
    // POP-IN: near trees dither out exactly where their distant cards dither in.
    float threshold=reveal_dither(FRAGCOORD.xy);
    if (kind>=12. ? threshold<1.-reveal : threshold>=reveal) discard;
    vec3 col=COLOR.rgb;
    if (kind>=12.) {
        vec2 st=vec2((UV.x-12.)*.25,UV.y);
        vec3 card=texture(woodland,st,-1.35).rgb;
        vec2 uv=vec2(fract(UV.x),UV.y);
        vec3 noise=texture(pigment,uv*.17+vec2(tint,.16),-.61).rgb;
        if(card.r<.17+.39*noise.g) discard;
        col=mix(vec3(.053,.033,.019),col,smoothstep(.004,.048,card.b));
        // Upper, sun-facing boughs catch the light while the inner crown
        // stays cool. Vary both the silhouette and exposure between stands.
        float side=dot(INV_VIEW_MATRIX[0].xz,vec2(-.906,.422));
        float light=uv.y*.73+side*(uv.x-.5)*.81+noise.r*.56+noise.g*.37+card.g*.42-.81;
        col*=mix(vec3(.14,.17,.23),vec3(1.,.96,.79),smoothstep(-.05,.68,light));
        col*=.65+.65*tint;
    } else if (kind>=6. && kind<=8.) {
        // A grazing cutout otherwise samples a very coarse mip across the
        // entire twig, turning tiny leaves into solid streaks.
        // The shadow pass must keep the same branch silhouette from the sun.
        float facing=abs(dot(NORMAL,VIEW));
        vec2 st=vec2((UV.x-6.)/3.,UV.y);
        vec3 leaf=texture(leaves,st,-.64+log2(max(.2,facing))*.75).rgb;
        float edge=smoothstep(.264,.51,facing);
        if(leaf.r*edge<.4) discard;
        col*=openness;
        // Correct for coverage in filtered texels to keep the fine tips bright.
        leaf.gb/=max(leaf.r,.45);
        NORMAL=normalize(crown_normal);
        if (kind==6.) {
            vec3 bud=mix(vec3(.073,.035,.026),vec3(.118,.17,.047),smoothstep(.025,.16,leaf.b));
            vec3 flower=mix(vec3(.61,.292,.061),col,smoothstep(.43,.64,leaf.b));
            col=mix(bud,flower,smoothstep(.22,.38,leaf.b));
            col*=mix(.72,1.16,exposure)*(.36+.98*leaf.g);
            col*=mix(vec3(.95,.83,.94),vec3(1.09,1.08,1.02),tint);
            EMISSION=.126*col;
        } else {
            col=mix(vec3(.067,.041,.019),col,smoothstep(.012,.115,leaf.b));
            col*=mix(.65,.94,exposure)*(.55+leaf.g*.78+leaf.b*.32);
            col*=mix(vec3(.76,.92,1.),vec3(1.11,1.03,.82),tint);
            if(kind==8.) col*=1.24;
            // Thin tips transmit warm light. Interior sprays stay cool and dark.
            float through=pow(max(0.,dot(-VIEW,mat3(VIEW_MATRIX)*vec3(-.75,.56,.35))),3.);
            EMISSION=col*(.073+(.12+.46*through)*leaf.b*openness);
            col*=mix(vec3(.52,.66,.82),vec3(1.07,1.,.88),smoothstep(.52,1.08,openness));
        }
    } else {
        vec2 grain=vec2(wp.x+wp.z,wp.y*.18);
        vec3 bark=texture(pigment,grain*.42).rgb;
        // Long, twisting fissures with a softer lichen glaze at the roots.
        float furrow=texture(pigment,grain*vec2(1.37,.56)+bark.rg*.18).g;
        col=mix(col,vec3(.078,.050,.034),.64)*(.32+smoothstep(.31,.77,.53*bark.r+.47*furrow+.19*bark.g));
        col=mix(col,vec3(.061,.083,.037),smoothstep(.57,.74,.57*bark.b+.55*furrow)*(.6-.6*exposure));
        col*=.84+.4*smoothstep(.03,.24,exposure);
    }
    // Let snow settle on the outer, upward-facing boughs of mountain pines.
    float snowline=smoothstep(144.,228.,wp.y)*smoothstep(1220.,1610.,-wp.z)
        *smoothstep(-120.,140.,-.55*wp.z-abs(wp.x));
    if(snowline>.01 && kind>=6.){
        float powder=texture(pigment,wp.xz*.08+wp.y*.014).b;
        float up=(mat3(INV_VIEW_MATRIX)*NORMAL).y;
        float cover=smoothstep(.47,.86,powder+.42*up);
        col=mix(col,vec3(.61,.74,.85)*(.67+.42*powder),cover*snowline);
    }
    EMISSION*=1.-.78*vale_night;
    ALBEDO=col;
    ROUGHNESS=1.;
}
