shader_type spatial;
render_mode unshaded,cull_disabled;
uniform vec3 haze:source_color;
varying float depth;
varying vec3 world;
#include "res://underside.gdshaderinc"
void vertex(){
 VERTEX=above_road(VERTEX,MODEL_MATRIX,CAMERA_VISIBLE_LAYERS);
 world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 depth=length((MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz);
}
void fragment(){
 vec3 albedo=pow(max(COLOR.rgb,vec3(.003)),vec3(2.2));
 float factor=max(albedo.b,max(albedo.r,albedo.g));
 vec3 normal=normalize(cross(dFdx(world),dFdy(world)));
 float soft=.48+.38*abs(normal.y)+.16*sin(world.y*3.);
 vec3 paint=albedo*mix(soft,1.16,smoothstep(.12,.65,factor));
 float fog=1.-exp(-.0039*max(0.,depth-12.));
 ALBEDO=mix(paint,haze,fog*.95);
}
