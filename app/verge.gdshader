shader_type spatial;
render_mode unshaded,cull_disabled;
uniform sampler2D atlas:source_color,filter_linear_mipmap,repeat_disable;
uniform sampler2D skyline:source_color,filter_linear_mipmap,repeat_disable;
uniform vec3 haze:source_color;
uniform vec3 sky_params;
varying float depth;
varying vec3 point;
varying vec3 sun;
// 每棟樓一個固定的亂數。內插過的值每個像素差一點點，拿去算亂數就會變成整片閃爍的雜點。
varying flat float block;
#include "res://underside.gdshaderinc"
void vertex(){
 VERTEX=above_road(VERTEX,MODEL_MATRIX,CAMERA_VISIBLE_LAYERS);
 block=floor(UV2.y*16.+.5)/16.;
 point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 depth=length(point-CAMERA_POSITION_WORLD);
 sun=vec3(-.48,.75,-.44);
}
float rand2(vec2 x){return fract(sin(dot(x,vec2(12.9898,78.233)))*15678.45);}
vec3 sample_tile(vec2 p,vec2 cell){
 vec2 z=1.-abs(mod(p,2.)-1.);
 return textureGrad(atlas,cell*.5+.004+z*.492,dFdx(p)*.49,dFdy(p)*.49).rgb;
}
void fragment(){
 float kind=UV2.x;
 vec2 st=UV;
 vec3 surface=vec3(.02,.04,.08);
 vec3 N=normalize(cross(dFdx(point),dFdy(point)));
 vec3 V=normalize(CAMERA_POSITION_WORLD-point);
 N*=mix(-1.,1.,step(0.,dot(N,V)));
 float facing=clamp(dot(sun,N),-.5,1.);
 float pole=exp(-abs(mod(st.x+10.,20.)-10.)*.59);
 if(kind<.5){
  // Layered stone cut, weathering and the snow line follow the real 3D profile.
  vec2 q=vec2(st.x*.139,st.y*.166+.15*sin(st.x*.32));
  vec3 rock=sample_tile(q,vec2(1.,0.));
  float noise=sample_tile(q*.28+1.75,vec2(1.,0.)).g;
  float brightness=.19+noise*1.47+facing*.11+.067*pole;
  surface=rock*vec3(.52,.68,.87)*brightness;
  surface+=vec3(.056,.064,.103)*max(N.y,0.)*.37;
  surface*=.48+.52*smoothstep(-.5,3.6,st.y);
 }else if(kind<1.5){
  vec3 snow=sample_tile(st*.095,vec2(0.,1.));
  float shade=.29+.06*sin(st.x*.6)+.11*facing+.17*pole;
  surface=snow*vec3(.61,.73,.94)*shade;
  surface*=.46+.54*smoothstep(-.3,1.6,st.y);
 }else if(kind<2.5){
  vec3 concrete=sample_tile(vec2(st.x*.206,st.y*.34),vec2(1.));
  float seam=step(.013,fract(st.x/4.));
  float edge=smoothstep(.55,.62,st.y);
  surface=concrete*vec3(.26,.34,.48)*(.48+.62*edge+.22*facing+pole*.54)*(.4+.6*seam);
  surface+=vec3(.012,.029,.045)*(1.-smoothstep(0.,.64,st.y));
 }else if(kind<3.5){
  // Corrugated steel, corner posts and gasket seals in local panel coordinates.
  float corr=smoothstep(.13,.24,abs(fract(st.x*4.3)-.5));
  vec3 patina=sample_tile(st*vec2(.104,.17),vec2(1.));
  float seam=step(.07,min(st.y,2.58-st.y))*step(.088,min(st.x,UV2.y-st.x));
  vec3 base=pow(COLOR.rgb,vec3(2.2));
  float key=.26+.32*corr+.32*st.y/2.58+.12*facing+.46*patina.r;
  surface=base*key*(.55+.45*seam);
  surface+=vec3(.012,.017,.026)*(.65+corr)+vec3(.03,.02,.009)*pole;
  if(st.y>1.15&&st.y<1.84&&st.x>.61&&st.x<1.18){
   surface+=vec3(.22,.17,.08)*step(.32,fract(st.y*22.));
  }
 }else if(kind<4.5){
  // Specular reflection of the horizon, broken by wind ripples on the bay.
  float rip=sample_tile(point.xz*.03,vec2(0.,1.)).r-.56;
  vec3 ray=reflect(-V,normalize(vec3(.037*rip,1.,.082*rip)));
  float u=sky_params.y+atan(ray.x,-ray.z)/sky_params.z;
  surface=textureLod(skyline,vec2(1.-abs(mod(u,2.)-1.),clamp(sky_params.x-ray.y*.8+sin(point.x*1.4)*.01,.18,.89)),2.1).rgb;
  surface*=vec3(.36,.43,.55)*(.9+.17*sin(point.z*4.1+34.*rip));
  surface+=vec3(.003,.013,.026);
 }else if(kind<5.5){
  vec2 unit=st*vec2(.64,.34);
  float id=rand2(floor(unit)+block);
  vec2 ledge=abs(fract(unit)-.5);
  // 窗戶小到快要和一個像素一樣大時，先糊開窗框，再換成整片樓的平均亮度，開車時才不會閃。
  vec2 span=max(fwidth(st*vec2(.64,.34)),vec2(.0001));
  float tiny=max(span.x,span.y);
  vec2 soft=min(span*.7,vec2(.3));
  float glass=(1.-smoothstep(.38-soft.x,.45+soft.x,ledge.x))*(1.-smoothstep(.21-soft.y,.28+soft.y,ledge.y));
  float shine=step(.63,id)*glass;
  vec3 wall=vec3(.007,.014,.026)*(.67+.35*sin(floor(st.x*.14)));
  vec3 windows=vec3(.007,.014,.026)*.5*glass+shine*mix(vec3(.37,.48,.68),vec3(.74,.48,.22),step(.77,id))*(id-.6)*1.9;
  float floors=.45+1.1*rand2(floor(unit/vec2(5.,4.))+block);
  vec3 far_glow=(vec3(.37,.48,.68)*.011+vec3(.74,.48,.22)*.051)*mix(floors,1.,smoothstep(1.4,3.4,tiny));
  surface=wall+mix(windows,far_glow,smoothstep(.32,.85,tiny));
  surface*=.65+.28*abs(facing);
 }else if(kind>6.5){
  // 隧道：下半面貼淺色小磁磚，上面是有水漬的水泥，頂燈每 8 公尺照亮一段。st.y 是沿著牆面往上的公尺數
  vec3 concrete=sample_tile(st*vec2(.125,.19),vec2(1.));
  float stain=sample_tile(st*vec2(.043,.09)+.37,vec2(1.)).g;
  vec2 cell=st*vec2(2.5,5.);
  vec2 thin=max(fwidth(cell),vec2(.0001));
  vec2 joint=smoothstep(vec2(.5)-vec2(.045,.09)-thin,vec2(.5)-vec2(.02,.04),abs(fract(cell)-.5));
  // 磁磚小到快一個像素時收掉接縫，開車才不會閃
  float grout=max(joint.x,joint.y)*(1.-smoothstep(.25,.7,max(thin.x,thin.y)));
  float ceramic=(1.-smoothstep(3.55,3.6,st.y));
  vec3 tile=vec3(.50,.55,.55)*(.78+.22*rand2(floor(cell)+3.))*(1.-.5*grout);
  tile*=mix(.42,1.,smoothstep(.12,.62,stain+st.y*.10));   // 車輪帶起來的髒水積在下面
  vec3 face=mix(concrete*vec3(.62,.70,.80)*(.55+.9*stain),tile,ceramic);
  float tube=exp(-abs(mod(st.x+4.,8.)-4.)*.42);
  float up=smoothstep(-.5,6.4,st.y)*(1.-.72*smoothstep(7.4,8.2,st.y));
  float seam=smoothstep(.006,.02,abs(fract(st.x/8.+.5)-.5));
  surface=face*(.10+.16*up+(.14+.42*up)*tube)*vec3(.92,1.,1.10)*(.45+.55*seam);
 }else{
  float wet=sample_tile(st*.32,vec2(1.)).g;
  float rim=pow(1.-max(0.,dot(N,V)),3.);
  surface=pow(COLOR.rgb,vec3(2.2))*(.45+.31*facing+.68*wet)+vec3(.06,.09,.145)*rim;
 }
 float mist=1.-exp(-.0046*max(0.,depth-14.));
 ALBEDO=mix(surface,haze,mist*.93);
}
