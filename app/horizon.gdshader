shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform sampler2D skyline:source_color,repeat_disable,filter_linear_mipmap;
uniform sampler2D clouds:source_color,repeat_disable,filter_linear_mipmap;
uniform float band29=-1.;
uniform vec3 projection=vec3(.53,.51,3.74);
uniform vec3 haze:source_color;
uniform float district=0.;
uniform vec3 leg_tone:source_color=vec3(1.0);
uniform float shower=0.;
varying vec3 direction;
void vertex(){
 direction=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz-CAMERA_POSITION_WORLD;
}
void fragment(){
 vec3 ray=normalize(direction);
 float yaw=atan(ray.x,-ray.z);
 float u=projection.y+yaw/projection.z;
 float v=projection.x-asin(clamp(ray.y,-.99,.99))*.94;
 // atan changes sign behind the panorama. Do not let the discontinuity
 // choose the coarsest mip, or draw a vertical line across a night sky.
 vec2 sky_uv=vec2(1.-abs(mod(u,2.)-1.),clamp(v,.003,.997));
 vec3 col=textureLod(skyline,sky_uv,1.).rgb;
 if(abs(yaw)>PI-.10){
  float opposite=u-sign(yaw)*TAU/projection.z;
  float other=1.-abs(mod(opposite,2.)-1.);
  col=mix(col,textureLod(skyline,vec2(other,sky_uv.y),1.).rgb,.5*smoothstep(PI-.10,PI,abs(yaw)));
 }
 if(band29>=0.){
  float x=1.-abs(mod(.56+.09*sin(district*1.9)+yaw/3.141593,2.)-1.);
  float y=(band29==2.?.71:.78)-1.42*asin(clamp(ray.y,-.99,.99));
  if(band29>=2.){
   // 寬幅雲帶繞一周，尾端和起點交疊。月面維持比例，海岸只有一條地平線。
   float arc=fract((band29==3.?.60:.54)+yaw/6.283185);
   float altitude=asin(clamp(ray.y,-.99,.99));
   float t=(band29==3.?.698:.68)-altitude*1.55;
   float cap=band29==3.?.062:.20;
   float row=t<cap?.032+(cap-.032)*exp((t-cap)/(cap-.032)):min(t,.963);
   float h=(band29+row)*.25;
   col=textureLod(clouds,vec2(.075+arc*.92,h),.25).rgb;
   if(arc>.925){
    vec3 overlap=textureLod(clouds,vec2(.075+(arc-1.)*.92,h),.25).rgb;
    col=mix(col,overlap,smoothstep(.925,1.,arc));
   }
   col=mix(col,vec3(.019,.039,.095),smoothstep(.43,.79,altitude));
   col=mix(col,haze*.35,smoothstep(.91,1.12,t));
  }else{
   vec3 bank=textureLod(clouds,vec2(x,(band29+clamp(y,.032,.968))*.25),1.).rgb;
   col=mix(col,bank,band29==0.?1.:smoothstep(-.18,-.025,ray.y));
   col=mix(col,vec3(.019,.039,.095),1.-smoothstep(-.19,.046,y));
  }
 }
 col=mix(col,vec3(.012,.028,.06),1.-smoothstep(-.38,.0,v));
 if(district==12.)col=col*vec3(1.19,.95,.78)+vec3(.108,.056,.025)*exp(-abs(ray.y-.065)*6.);
 if(district==13.)col=mix(col*vec3(.64,.84,.83),haze,.35);
 if(district==14.)col=col*vec3(.71,.35,.92)+vec3(.058,.012,.098)*exp(-abs(ray.y-.025)*6.);
 if(district>=15.){
  float band=exp(-abs(ray.y-.014)*8.);
  col=col*vec3(.23,.34,.56)+band*(district==17.?vec3(.14,.036,.093):vec3(.014,.082,.16));
  col=mix(col,haze,(.06+.31*shower)*band);
 }
 ALBEDO=leg_tone*mix(col,haze,.085*exp(-abs(ray.y)*5.));
}
