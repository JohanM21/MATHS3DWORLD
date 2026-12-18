shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never;
void fragment(){
 ALBEDO=vec3(.001,.002,.006);
 ALPHA=.78*pow(max(0.,1.-length(UV*2.-1.)),1.6);
}
