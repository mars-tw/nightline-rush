shader_type spatial;
render_mode unshaded,cull_disabled;
uniform sampler2D trees:source_color,filter_linear_mipmap,repeat_disable;
uniform sampler2D detail:source_color,filter_linear_mipmap,repeat_disable;
uniform float tundra=0.;
uniform vec3 haze:source_color;
varying float depth;
#include "res://underside.gdshaderinc"
void vertex(){
 VERTEX=above_road(VERTEX,MODEL_MATRIX,CAMERA_VISIBLE_LAYERS);
 depth=length((MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz);}
void fragment(){
 bool closeup=UV2.x>.5;
 vec4 leaf=closeup?texture(detail,UV):texture(trees,UV);
 if(leaf.a<.36)discard;
 float height=closeup?1.-fract(UV.y*2.):1.-UV.y;
 float mist=1.-exp(-.0052*max(0.,depth-10.)-.39*UV2.y);
 vec3 key=mix(vec3(.66,.81,.88),vec3(.81,.93,1.08),tundra);
 vec3 c=leaf.rgb*key*COLOR.rgb*(.25+.78*height);
 if(closeup)c*=1.31;
 c+=vec3(.088,.052,.031)*height*height*leaf.g;
 ALBEDO=mix(c+vec3(.004,.012,.021),haze,mist);
}
