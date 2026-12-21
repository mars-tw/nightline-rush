shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform sampler2D skyline:source_color,repeat_disable,filter_linear_mipmap;
uniform vec3 projection=vec3(.53,.51,3.74);
uniform vec3 haze:source_color;
uniform float district=0.;
uniform float shower=0.;
varying vec3 direction;
void vertex(){
 direction=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz-CAMERA_POSITION_WORLD;
}
void fragment(){
 vec3 ray=normalize(direction);
 float u=projection.y+atan(ray.x,-ray.z)/projection.z;
 float v=projection.x-asin(clamp(ray.y,-.99,.99))*.94;
 vec3 col=texture(skyline,vec2(1.-abs(mod(u,2.)-1.),clamp(v,.003,.997))).rgb;
 col=mix(col,vec3(.012,.028,.06),1.-smoothstep(-.38,.0,v));
 if(district==12.)col=col*vec3(1.19,.95,.78)+vec3(.108,.056,.025)*exp(-abs(ray.y-.065)*6.);
 if(district==13.)col=mix(col*vec3(.64,.84,.83),haze,.35);
 if(district==14.)col=col*vec3(.71,.35,.92)+vec3(.058,.012,.098)*exp(-abs(ray.y-.025)*6.);
 if(district>=15.){
  float band=exp(-abs(ray.y-.014)*8.);
  col=col*vec3(.23,.34,.56)+band*(district==17.?vec3(.14,.036,.093):vec3(.014,.082,.16));
  col=mix(col,haze,(.06+.31*shower)*band);
 }
 ALBEDO=mix(col,haze,.085*exp(-abs(ray.y)*5.));
}
