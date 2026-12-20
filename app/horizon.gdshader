shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform sampler2D skyline:source_color,repeat_disable,filter_linear_mipmap;
uniform vec3 projection=vec3(.53,.51,3.74);
uniform vec3 haze:source_color;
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
 ALBEDO=mix(col,haze,.085*exp(-abs(ray.y)*5.));
}
