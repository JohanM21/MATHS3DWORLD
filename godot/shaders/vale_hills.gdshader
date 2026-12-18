shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
#include "res://shaders/vale_map.gdshaderinc"

uniform sampler2D masonry : filter_linear_mipmap,repeat_enable;
uniform sampler2D granite : filter_linear_mipmap,repeat_enable;
varying vec3 pos;


// One rectangular grid with exponentially wider cells away from the player.
// Each band stays on the same world samples as the camera moves.
vec2 grid(vec2 q, vec2 eye) {
    vec2 k = abs(q);
    // Keep 8–16 m samples across the skyline, with wider spacing beyond it.
    vec2 step_size = exp2(1.0+step(40.,k)+step(68.,k)+step(106.,k)+step(166.,k)+step(194.,k));
    vec2 offset = 2.*(k+max(k-40.,0.)+2.*max(k-68.,0.)+4.*max(k-106.,0.)
        +8.*max(k-166.,0.)+16.*max(k-194.,0.));
    return clamp(round(eye/step_size)*step_size+sign(q)*offset,vec2(-1792.),vec2(1792.));
}

void vertex() {
    vec2 p = grid(VERTEX.xz, CAMERA_POSITION_WORLD.xz);
    VERTEX = vec3(p.x,elevation(field(p)),p.y);
    pos = VERTEX;
}

void fragment() {
    vec2 p=pos.xz;
    float d=distance(CAMERA_POSITION_WORLD,pos);
    vec4 data=field(p);
    // Read the original 2 m relief per pixel, independent of geometry LOD.
    // Sample both sides so the lighting stays fixed as the grid recentres.
    vec2 dx=vec2(2.,0.);
    vec2 west_east=vec2(elevation(field(p-dx)),elevation(field(p+dx)));
    vec2 north_south=vec2(elevation(field(p-dx.yx)),elevation(field(p+dx.yx)));
    vec3 n=normalize(vec3(west_east.x-west_east.y,4.,north_south.x-north_south.y));
    float altitude=elevation(data);
    float convex=altitude-.25*dot(west_east+north_south,vec2(1.));
    vec3 a=texture(pigment,p*.0016).rgb;
    vec3 b=texture(pigment,p*.017).rgb;
    vec3 c=texture(pigment,p*.147).rgb;
    vec4 stones=texture(granite,p*.24);
    float rock=smoothstep(.096,.272,1.-n.y+.16*(b.r-.5)+.1*(a.g-.5)+.21*smoothstep(95.,175.,pos.y));
    float pasture=clamp(a.b*.64+a.r*.52+b.b*.38-.29,0.,1.);
    vec3 meadow=mix(vec3(.035,.099,.037),vec3(.267,.344,.087),pasture);
    meadow=mix(meadow,vec3(.43,.328,.087),smoothstep(.59,.93,a.r+b.r*.19)*.69);
    meadow*=.58+.29*b.r+.34*c.r+.18*stones.r;
    // Blend strata across the cliff faces. Long fissures interrupt the snow
    // line, with dark stone showing through on steep, exposed ribs.
    float alpine=smoothstep(58.,164.,altitude);
    vec2 strata=vec2(dot(p,vec2(.79,.61)),pos.y+.32*p.x-.11*p.y);
    vec4 ledge=texture(granite,strata*.005,-.55);
    vec4 bedding=texture(granite,vec2(.37*p.x-.93*p.y,pos.y-.21*p.y)*.019,-.45);
    float seams=ledge.r*.63+bedding.r*.37;
    float relief=clamp(.97+.33*convex+1.53*(seams-.55),.45,1.31);
    vec3 cliff=mix(vec3(.042,.057,.086),vec3(.317,.285,.253),.44*a.g+.56*ledge.a);
    cliff*=relief*(.77+.39*c.r);
    vec3 col=mix(meadow,cliff,rock);
    vec2 facets=(ledge.gb-.5)*.81+(bedding.gb-.5)*.61;
    n=normalize(n+vec3(facets.x,facets.y,-facets.x*.52)*rock);
    float frost=altitude+186.*(n.y-.79)+62.*(a.r-.5)+111.*(seams-.55);
    float snow=smoothstep(179.,202.,frost)*smoothstep(.33,.74,n.y+.18*(a.g-.5));
    col=mix(col,vec3(.714,.79,.87)*(.78+.36*seams),snow);
    col*=mix(1.,clamp(.96+convex*.21,.65,1.1),alpine);
    float strand=1.-smoothstep(.31,3.8,pos.y+2.6*(b.r-.5));
    float path=smoothstep(.23,.71,data.b+.46*(b.r-.5)+.27*(c.g-.5));
    vec3 sand=mix(vec3(.166,.107,.068),vec3(.48,.361,.21),b.b*.54+c.r*.46);
    sand*=.52+.72*stones.r+.17*smoothstep(.34,.58,c.g);
    col=mix(col,sand,max(path,strand));
    col*=.55+.45*smoothstep(.05,.87,pos.y);
    float paved=city(p);
    float axis=min(abs(p.x-64.),min(abs(p.x+556.),abs(p.x-612.)));
    float kerb=1.-smoothstep(.11,.15,abs(axis-5.8));
    float verge=smoothstep(5.72,5.75,axis);
    vec4 stone=texture(masonry,mix(p,p.yx,verge)/4.3,-.48);
    vec3 paving=mix(vec3(.124,.116,.108),vec3(.374,.326,.263),stone.a);
    paving*=(.15+stone.r*1.27)*(.62+.52*b.b)*(.86+.24*c.r);
    paving*=1.-.24*verge-.48*kerb;
    col=mix(col,paving,paved);
    vec2 bump=mix(stones.gb,stone.gb,paved)*2.-1.;
    bump*=mix(.12,.43,max(paved,max(strand,path)))*(1.-smoothstep(27.,89.,d));
    NORMAL=normalize(mat3(VIEW_MATRIX)*(n+vec3(bump.x,0.,bump.y)));
    // High, slow cloud shadows break up the full-sun plains.
    float cloud=texture(pigment,p*.00094-vec2(.00062,.00027)*TIME).b;
    ALBEDO=col*data.a*(1.-.31*smoothstep(.47,.78,cloud));
    ROUGHNESS=.89;
}
