shader_type spatial;
render_mode unshaded,cull_disabled;
// 街屋：光已經算進貼圖和頂點色，手機上只查一次圖。
uniform sampler2D atlas:source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform vec3 haze:source_color=vec3(.2,.21,.3);
uniform float cut=0.;
uniform float shift=0.;
varying float depth;
#include "res://underside.gdshaderinc"
void vertex(){
 VERTEX=above_road(VERTEX,MODEL_MATRIX,CAMERA_VISIBLE_LAYERS);
 depth=length((MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz);}
void fragment(){
 vec4 c=texture(atlas,UV);
 if(cut>.5&&c.a<.45)discard;
 vec3 lit=c.rgb*COLOR.rgb*3.;
 float mist=1.-exp(-.0040*max(0.,depth-20.));
 // 亮的窗和招牌穿得過霧，牆會先淡掉
 float glow=smoothstep(.25,.9,max(lit.r,max(lit.g,lit.b)));
 ALBEDO=mix(lit,haze,mist*mix(.86,.45,glow));
}
