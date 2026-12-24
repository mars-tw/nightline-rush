shader_type spatial;
render_mode unshaded,cull_disabled,blend_add,depth_draw_never,shadows_disabled;
uniform sampler2D sheet:source_color,filter_linear_mipmap,repeat_disable;
void fragment(){
 vec3 c=texture(sheet,UV).rgb;
 float l=dot(c,vec3(.3,.45,.25));
 vec3 amber=vec3(1.,.46,.13)*l*1.7+vec3(.5)*l*l;
 ALBEDO=mix(c,amber,COLOR.r)*COLOR.g*1.25*smoothstep(0.,.55,COLOR.b);
}
