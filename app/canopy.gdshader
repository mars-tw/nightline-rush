shader_type spatial;
render_mode unshaded,cull_disabled;
uniform sampler2D trees:source_color,filter_linear_mipmap,repeat_disable;
uniform vec3 haze:source_color;
varying float depth;
#include "res://underside.gdshaderinc"
void vertex(){
 VERTEX=above_road(VERTEX,MODEL_MATRIX,CAMERA_VISIBLE_LAYERS);
 depth=length((MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz);}
void fragment(){
 vec4 leaf=texture(trees,UV);
 if(leaf.a<.34)discard;
 float mist=1.-exp(-.0052*max(0.,depth-10.));
 vec3 c=leaf.rgb*vec3(.46,.59,.81)*(.21+.64*(1.-UV.y))*COLOR.rgb;
 ALBEDO=mix(c+vec3(.002,.009,.018),haze,mist);
}
