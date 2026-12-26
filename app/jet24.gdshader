shader_type spatial;
render_mode unshaded,cull_disabled,blend_add,depth_draw_never,shadows_disabled;
uniform sampler2D sheet:source_color,filter_linear_mipmap,repeat_disable;
void fragment(){
 vec3 c=texture(sheet,UV).rgb;
 float l=dot(c,vec3(.3,.45,.25));
 // 外焰保留原圖細紋。中心較短、更亮，退油換檔與出彎轉為琥珀色。
 vec3 amber=vec3(1.,.31,.059)*l*1.83+vec3(.59,.42,.19)*l*l;
 vec3 blue=c*vec3(.51,.93,1.17)+vec3(.016,.36,.45)*l;
 vec3 core=vec3(.47,.61,.68)*l*l*COLOR.a;
 ALBEDO=(mix(blue,amber,COLOR.r)+core)*COLOR.g*1.28*smoothstep(.02,.44,COLOR.b);
}
