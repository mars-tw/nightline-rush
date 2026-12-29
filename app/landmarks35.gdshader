shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D scene:source_color,filter_linear_mipmap,repeat_disable;
uniform sampler2D shore:source_color,filter_linear_mipmap,repeat_disable;
uniform sampler2D upland:source_color,filter_linear_mipmap,repeat_disable;
uniform sampler2D posts:source_color,filter_linear_mipmap,repeat_disable;
uniform sampler2D midway:source_color,filter_linear_mipmap,repeat_disable;
uniform sampler2D stands:source_color,filter_linear_mipmap,repeat_disable;
uniform vec3 haze:source_color;
varying float metres;
#include "res://underside.gdshaderinc"

void vertex(){
 VERTEX=above_road(VERTEX,MODEL_MATRIX,CAMERA_VISIBLE_LAYERS);
 metres=length((MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz);
}

void fragment(){
 // 圖集留白窄，遠處停止往更小的 mip 找顏色，以免隔壁那格滲出來。
 float footprint=max(length(dFdx(UV)),length(dFdy(UV)));
 float lod=clamp(log2(max(.001,footprint*1250.)),0.,3.0);
 vec4 texel;
 if(UV2.x<.5)texel=textureLod(scene,UV,lod);
 else if(UV2.x<1.5)texel=textureLod(shore,UV,lod);
 else if(UV2.x<2.5)texel=textureLod(upland,UV,lod);
 else if(UV2.x<3.5)texel=textureLod(posts,UV,min(lod,2.5));
 else if(UV2.x<4.5)texel=textureLod(midway,UV,lod);
 else texel=textureLod(stands,UV,lod);
 if(texel.a<.38)discard;
 float lamp=smoothstep(.28,.93,max(texel.r,max(texel.g,texel.b)));
 float shade=mix(.58,1.,smoothstep(.01,.4,UV2.y));
 vec3 lit=texel.rgb*mix(vec3(.84,.90,1.),vec3(1.23,1.16,1.06),lamp)*shade;
 if(UV2.x>2.5&&UV2.x<3.5){
  // 保留玻璃燈罩的亮芯，立柱的金屬高光壓低，遠處仍認得各區的燈色。
  float crown=smoothstep(.54,.78,UV2.y);
  lit*=.72+.34*crown+1.14*lamp*crown;
  lit+=vec3(.012,.02,.037)*shade;
 }
 float fog=1.-exp(-.0036*max(0.,metres-18.));
 ALBEDO=mix(lit,haze,fog*mix(.94,.50,lamp));
}
