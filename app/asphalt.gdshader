shader_type spatial;
render_mode unshaded,cull_disabled;
uniform sampler2D atlas:source_color,filter_linear_mipmap,repeat_disable;
uniform vec3 haze:source_color;
uniform float open_air=0.;
uniform sampler2D grit : repeat_enable, filter_linear_mipmap;
uniform vec2 driver;
uniform vec4 traffic[5];
uniform vec3 accent : source_color = vec3(.2,.93,1.);
uniform float wet=0.;
uniform float powder=0.;
uniform float subway=0.;
uniform float brake=0.;
uniform float gas=0.;
// 倒過來的鏡頭拍到的畫面（slipstream.gd 每格擺好），路面照水漬深淺映出來
uniform sampler2D mirror : source_color, filter_linear, repeat_disable;
uniform float mirror_on=0.;
uniform sampler2D puddles : repeat_enable, filter_linear_mipmap; // 白的是積水
uniform float base_shine=.50;  // 正上方往下看也有的倒影，自己車尾下面靠這個
uniform float shine=2.4;       // 倒影整體強弱
uniform float streak_len=2.4;  // 燈光往下拖多長
uniform float darken=.74;      // 濕了以後柏油壓多暗
uniform float glitter=.62;       // 粗石子上的碎光
varying vec3 place;
varying float fog;
void vertex(){place=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;fog=smoothstep(84.,380.,- (MODELVIEW_MATRIX*vec4(VERTEX,1.)).z);}
float lineAt(float x,float pos,float radius,float blur){return 1.-smoothstep(radius,radius+blur,abs(x-pos));}
void fragment(){
 float x=UV.x,d=UV.y,w=abs(x);
 vec2 st=vec2(x,d);
 float freq=texture(grit,st*vec2(.076,.041)).r;
 float grain=texture(grit,st*vec2(.63,.36)).g;
 float scratches=texture(grit,st*vec2(.61,.008)).b;
 float patches=texture(grit,st*vec2(.19,.063)).r;
 float tunnel=(1.-open_air)*smoothstep(54.,63.,mod(d+subway,820.))*(1.-smoothstep(224.,237.,mod(d+subway,820.)));
 // 隧道裡淋不到雨，只有洞口附近有車輪帶進來的水，越往裡越乾
 float along=mod(d+subway,820.);
 float inside=(1.-open_air)*smoothstep(56.,92.,along)*(1.-smoothstep(196.,235.,along));
 float damp=wet*(1.-.80*inside);
 float aa=clamp(fwidth(x)*.85,.006,.15);
 vec2 surface=vec2(x*.298+d*.043,d*.282-x*.046);
 vec2 mirror_uv=(1.-abs(mod(surface,2.)-1.))*.486+.007;
 vec3 aggregate=textureGrad(atlas,mirror_uv,dFdx(surface)*.49,dFdy(surface)*.49).rgb;
 vec3 tar=(.009+.59*aggregate)*vec3(.76,.87,1.06);
 tar*=.74+.66*freq;
 tar*=.56+.43*grain+.39*scratches;
 tar*=1.-.44*lineAt(mod(w,4.),1.18,.21,.32);
 tar*=1.-.34*lineAt(w,4.85,.08,.17);
 tar*=1.-.49*lineAt(mod(d+freq*.22,21.),.3,.027,.036);
 tar*=1.-.55*lineAt(w,5.96,.019+aa*.3,aa);
 tar*=1.-tunnel*.67;
 float from=mod(d+8.,20.)-10.;
 float lamp=exp(-abs(from)*.55);
 vec3 city=mix(vec3(.11,.21,.38),vec3(.19,.15,.08),step(0.,x));
 float sheen=(.25+freq*grain*1.2+scratches*.85+patches*.34)*(.57+damp*.71);
 tar+=sheen*city*lineAt(w,4.35+patches*.8,.06,2.2)*(.18+lamp*.65);
 // Separate long water reflections from dry aggregate. Keep the lane paint unbroken.
 float pool=damp*smoothstep(.29,.68,patches*.59+freq*.41);
 float rivulet=abs(w-5.28+(scratches-.5)*.45+(grain-.5)*.36);
 tar=mix(tar,tar*vec3(.55,.66,.79)+vec3(.014,.024,.047),pool*.75);
 float fake=1.-.85*mirror_on; // 有真的倒影時，以前用算式補的反光收掉
 tar+=fake*accent*pool*(.044+.46*lamp)*exp(-rivulet*1.93)*(.6+grain);
 float gleam=exp(-abs(w-4.45+(patches-.52)*.85)*2.9);
 tar+=vec3(.36,.27,.19)*gleam*(.15+.95*lamp)*sheen*(.46+damp)*(.4+grain);
 tar+=vec3(.036,.058,.098)*sheen*(.15+.72*damp)*(.34+scratches);
 tar*=.67+.33*smoothstep(.02,2.1,7.55-w);
 tar+=sheen*accent*(.038+.12*tunnel)*pow(w/7.4,3.);
 tar+=tunnel*sheen*vec3(.093,.11,.17)*exp(-abs(mod(d+3.,8.)-4.)*.61);
 // Broken painted lanes and solid lines are in track coordinates, never screen space.
 float stripe=max(lineAt(w,6.4,.08,aa),lineAt(w,2.26,.069,aa)*(1.-smoothstep(3.75,3.96,mod(d,10.))));
 tar=mix(tar,vec3(.67,.77,.83)*(.28+.62*grain+.20*lamp),stripe);
 tar=mix(tar,vec3(.033,.048,.054),step(6.59,w));
 tar=mix(tar,mix(vec3(.82,.054,.022),vec3(.69,.77,.77),step(1.96,mod(d,4.)))*(.5+.42*grain),step(6.77,w));
 tar=mix(tar,vec3(.046,.053,.059),step(7.24,w));
 vec2 dl=st-driver;
 float forward=smoothstep(-.5,2.,dl.y)*exp(-max(0.,dl.y-7.)*.064);
 float headlamps=1.-smoothstep(1.,2.55+max(0.,dl.y)*.45,abs(dl.x));
 tar+=vec3(.13,.17,.21)*forward*headlamps*sheen*(.46+aggregate.r*3.5);
 float streak=exp(-abs(abs(dl.x)-.72)*6.);
 tar+=fake*vec3(.36,.009,.001)*streak*damp*exp(-abs(dl.y+2.2)*.39)*step(dl.y,-2.2);
 float behind=exp(-abs(dl.y+2.52)*.95);
 float lamps=exp(-abs(abs(dl.x)-.7)*2.85);
 tar+=mix(1.,.35,mirror_on*damp)*behind*lamps*(vec3(.42,.008,.001)*(.56+brake*1.55)+gas*vec3(.045,.56,1.8))*sheen;
 tar*=1.-.47*(1.-smoothstep(1.1,2.2,abs(dl.x)))*(1.-smoothstep(2.,3.,abs(dl.y)));
 for(int i=0;i<5;i++){
  vec2 q=st-traffic[i].xy;
  if(abs(q.y)<12. && abs(q.x)<3.){
   float light=exp(-abs(abs(q.x)-.71)*4.4)*exp(-abs(q.y+2.46)*.73);
   tar*=1.-.8*(1.-smoothstep(.87,1.47,abs(q.x)))*(1.-smoothstep(1.76,2.56,abs(q.y)));
   tar+=(vec3(.39,.004,.003)+traffic[i].z*vec3(.015,.16,.4))*light*sheen;
  }
 }
 if(mirror_on>.5){
  vec3 look=normalize(CAMERA_POSITION_WORLD-place);
  float graze=pow(1.-clamp(look.y,0.,1.),4.);
  // 水窪清楚、薄水膜糊。粗糙處把倒影拉長，濕柏油才像濕柏油。
  // 一張蓋寬 11、長 19 公尺，順著路拉長。雨小的時候只剩中間一塊。
  float pond=texture(puddles,vec2(x/11.+.17,d/19.)).r;
  float puddle=smoothstep(mix(.92,.42,damp),mix(.99,.60,damp),pond)*step(.1,damp);
  float rough=mix(1.,.16,puddle);
  vec2 bump=(vec2(grain,scratches)-.5)*rough;
  vec2 base=vec2(SCREEN_UV.x,1.-SCREEN_UV.y)+vec2(bump.x*.007,bump.y*.014);
  float reach=(.010+.050*rough)*streak_len;
  float shift=(grain-.5)*.40;   // 每顆石子錯開滿一格，取樣少也不會看到一塊塊重複
  vec3 seen=vec3(0.);float sum=0.;
  for(int i=0;i<7;i++){
   float k=(float(i)-3.)/3.+shift;
   float weight=exp(-1.5*k*k);
   vec3 tap=texture(mirror,clamp(base+vec2(k*rough*.0035,k*reach),vec2(.002),vec2(.998))).rgb;
   // 燈和招牌比牆亮得多，讓它們主導這條光
   float hot=max(tap.r,max(tap.g,tap.b));
   seen+=tap*(.58+5.4*(1.-.75*tunnel)*smoothstep(.22,.8,hot))*weight;sum+=weight;
  }
  seen/=sum;
  float speck=mix(1.,.30+2.6*grain*grain,glitter*(1.-puddle));
  float film=damp*mix(.55,1.,puddle)*speck;
  float amount=shine*film*(base_shine+(1.-base_shine)*graze)*(1.-.55*stripe);
  // 濕柏油又暗又偏中性，藍色只留在水窪映的天空
  float grey=dot(tar,vec3(.30,.55,.15));
  tar=mix(tar,vec3(grey)*vec3(1.02,1.,.97),.55*damp*(1.-stripe));
  tar*=1.-darken*damp*mix(.80,1.,puddle)*(1.-.75*stripe);
  tar+=seen*amount;
  // 自己的尾燈貼著地面，倒影被保桿擋掉大半，這裡補一道往後拖的紅光，踩煞車更亮
  float back=-dl.y-2.35;
  float pair=exp(-abs(abs(dl.x)-.50)*5.2);
  tar+=vec3(1.,.035,.02)*pair*smoothstep(-.25,.15,back)*exp(-max(0.,back)*.62)*damp*(.16+.34*brake)*mix(speck,1.,.35);
 }
 if(powder>0.){
  // Wind-packed snow builds on the verge. The asphalt and painted lane stay visible in the wheel paths.
  vec2 drift_uv=1.-abs(mod(st*vec2(.26,.146),2.)-1.);
  vec3 frost=texture(atlas,drift_uv*.48+vec2(.01,.51)).rgb*vec3(.54,.68,.83);
  float crest=smoothstep(2.9,6.75,w+1.14*freq+patches*.72);
  float ridges=smoothstep(.22,.85,abs(mod(w+.62,2.21)-1.105)+scratches*.13);
  float settled=mix(.17*ridges,.83,crest)*powder*(1.-inside)*(1.-stripe*.85);
  tar=mix(tar,frost*(.72+grain*.31),settled);
 }
 ALBEDO=mix(tar,haze,fog*.86);
}
