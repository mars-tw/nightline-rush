shader_type canvas_item;
render_mode unshaded;
uniform float speed;
uniform float boost;
uniform float bend;
uniform float damage;
// x 濕度、y 行車時鐘、z 風壓、w 高畫質。雨滴取自車窗雨紋貼圖。
uniform vec4 glass=vec4(0.);
uniform sampler2D drops:filter_linear,repeat_enable;
// x weather, y exposure, z integrated air speed, w simulation time.
uniform vec4 squall=vec4(0.);
uniform sampler2D flurries:filter_linear,repeat_enable;
uniform bool economy=false;
float flake_band(vec2 ray, float cycle, float depth){
 float age=fract(cycle);
 float z=depth*(1.38-age);
 // Distant crystals converge towards the vanishing point and spread as the car passes through.
 vec2 atlas=ray*z+vec2(.51,.44)+floor(cycle)*vec2(.361,.599);
 atlas+=vec2(.041*sin(2.6*squall.w+depth+ray.y),-.21*squall.w);
 return texture(flurries,atlas).r*smoothstep(.0,.21,age)*(1.-smoothstep(.74,1.,age));
}
void fragment(){
 vec2 p=UV-vec2(.5+.12*bend,.427);
 float edge=smoothstep(.222,.618,length(p*vec2(1.,.76)));
 float blur=(speed*.075+boost*.112+abs(bend)*.056)*edge*edge;
 vec2 ray=(p+vec2(bend*.52,0.))*blur;
 vec3 rgb=texture(TEXTURE,UV).rgb;
 // Apply a small contrast-aware resolve around the car. Keep HUD text outside this pass.
 if(!economy&&edge<.32&&UV.y>.34){
  vec2 dx=vec2(TEXTURE_PIXEL_SIZE.x,.0);
  vec2 dy=vec2(.0,TEXTURE_PIXEL_SIZE.y);
  vec3 a=texture(TEXTURE,UV+.76*dx).rgb;
  vec3 b=texture(TEXTURE,UV-.76*dx).rgb;
  vec3 c=texture(TEXTURE,UV+.76*dy).rgb;
  vec3 d=texture(TEXTURE,UV-.76*dy).rgb;
  vec3 contrast=abs(a-b)+abs(c-d);
  rgb=mix(rgb,(a+b+c+d)*.25,.44*smoothstep(.07,.38,dot(contrast,vec3(.27,.61,.12))));
 }
 if(!economy&&blur>.00035){
  for(int i=1;i<8;i++) rgb+=texture(TEXTURE,UV-ray*float(i)/7.).rgb;
  rgb*=.125;
 }
 float vignette=smoothstep(.27,.72,length(UV-.5));
 rgb=(rgb-.34)*1.058+.34;
 rgb*=1.-vignette*.42;
 rgb+=vec3(.013,.021,.044)*vignette;
 rgb+=vignette*vignette*(boost*vec3(.01,.12,.21)+damage*vec3(.77,.072,.01));
 if(glass.x>.025){
  // 同張雨紋按撞擊時間先聚成水珠，之後被氣流拉長。不同區塊依次換新。
  vec2 tile=UV*vec2(4.,3.);
  vec2 cell=floor(tile);
  vec2 local=fract(tile);
  float tick=glass.y+dot(cell,vec2(.43,.72));
  float life=fract(tick);
  float drag=life*life*(.48+.48*glass.z);
  vec2 offset=fract(floor(tick)*vec2(.391,.177)+cell.yx*vec2(.592,.318));
  vec2 stain=local*vec2(.266,1.04-.41*drag)+offset;
  stain-=vec2((.5-UV.x)*glass.z*.08+bend*.12,.32)*drag;
  vec4 bead=texture(drops,stain);
  vec2 border=min(local,1.-local);
  float envelope=smoothstep(.0,.044,min(border.x,border.y))*smoothstep(.0,.064,life)*(1.-smoothstep(.55,1.,life));
  float wet=glass.x*envelope*smoothstep(.13,.42,length((UV-.5)*vec2(1.2,.84)));
  vec2 normal=vec2(dFdx(bead.a),dFdy(bead.a));
  if(glass.w>.5&&wet*bead.a>.018){
   vec2 bent=clamp(UV+normal*vec2(.036,.059),vec2(.001),vec2(.999));
   rgb=mix(rgb,textureLod(TEXTURE,bent,0.).rgb,.85*wet*bead.a);
  }
  float rim=clamp(dot(normal,vec2(-.71,.82)),0.,.62);
  rgb+=wet*bead.a*(bead.rgb*.34+vec3(.69,.85,1.)*rim);
 }
 if(squall.y>.01){
  vec2 sight=p*vec2(TEXTURE_PIXEL_SIZE.y/TEXTURE_PIXEL_SIZE.x,1.);
  float air=squall.y*(.48+.52*edge);
  if(squall.x>2.5){
   float flow=squall.z*.61;
   float frost=flake_band(sight,flow,1.19)+flake_band(sight,flow+.5,.76);
   if(!economy)frost+=.74*flake_band(sight,flow*.7+.26,1.91);
   rgb=mix(rgb,vec3(.84,.94,1.),min(.9,frost*air*1.55));
  }else if(squall.x<1.5){
   vec2 gust=vec2(.14*bend,.94)*squall.w;
   vec2 slant=sight*vec2(3.40,1.02)-gust;
   slant.x+=.07*sin(squall.w*1.2+sight.y)+sight.x*sight.y*glass.z*.22;
   float water=texture(drops,slant).a;
   if(!economy)water+=.74*texture(drops,slant*.67-gust*.63).a;
   rgb+=vec3(.47,.72,.94)*water*air*.58;
  }
 }
 COLOR=vec4(rgb,1.);
}
