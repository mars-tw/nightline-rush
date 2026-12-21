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
uniform float subway=0.;
uniform float brake=0.;
uniform float gas=0.;
varying float fog;
void vertex(){fog=smoothstep(84.,380.,- (MODELVIEW_MATRIX*vec4(VERTEX,1.)).z);}
float lineAt(float x,float pos,float radius,float blur){return 1.-smoothstep(radius,radius+blur,abs(x-pos));}
void fragment(){
 float x=UV.x,d=UV.y,w=abs(x);
 vec2 st=vec2(x,d);
 float freq=texture(grit,st*vec2(.076,.041)).r;
 float grain=texture(grit,st*vec2(.63,.36)).g;
 float scratches=texture(grit,st*vec2(.61,.008)).b;
 float patches=texture(grit,st*vec2(.19,.063)).r;
 float tunnel=(1.-open_air)*smoothstep(54.,63.,mod(d+subway,820.))*(1.-smoothstep(224.,237.,mod(d+subway,820.)));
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
 float sheen=(.25+freq*grain*1.2+scratches*.85+patches*.34)*(.57+wet*.71);
 tar+=sheen*city*lineAt(w,4.35+patches*.8,.06,2.2)*(.18+lamp*.65);
 // Separate long water reflections from dry aggregate. Keep the lane paint unbroken.
 float pool=wet*smoothstep(.29,.68,patches*.59+freq*.41);
 float rivulet=abs(w-5.28+(scratches-.5)*.45+(grain-.5)*.36);
 tar=mix(tar,tar*vec3(.55,.66,.79)+vec3(.014,.024,.047),pool*.75);
 tar+=accent*pool*(.044+.46*lamp)*exp(-rivulet*1.93)*(.6+grain);
 float shine=exp(-abs(w-4.45+(patches-.52)*.85)*2.9);
 tar+=vec3(.36,.27,.19)*shine*(.15+.95*lamp)*sheen*(.46+wet)*(.4+grain);
 tar+=vec3(.036,.058,.098)*sheen*(.15+.72*wet)*(.34+scratches);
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
 tar+=vec3(.36,.009,.001)*streak*wet*exp(-abs(dl.y+2.2)*.39)*step(dl.y,-2.2);
 float behind=exp(-abs(dl.y+2.52)*.95);
 float lamps=exp(-abs(abs(dl.x)-.7)*2.85);
 tar+=behind*lamps*(vec3(.42,.008,.001)*(.56+brake*1.55)+gas*vec3(.045,.56,1.8))*sheen;
 tar*=1.-.47*(1.-smoothstep(1.1,2.2,abs(dl.x)))*(1.-smoothstep(2.,3.,abs(dl.y)));
 for(int i=0;i<5;i++){
  vec2 q=st-traffic[i].xy;
  if(abs(q.y)<12. && abs(q.x)<3.){
   float light=exp(-abs(abs(q.x)-.71)*4.4)*exp(-abs(q.y+2.46)*.73);
   tar*=1.-.8*(1.-smoothstep(.87,1.47,abs(q.x)))*(1.-smoothstep(1.76,2.56,abs(q.y)));
   tar+=(vec3(.39,.004,.003)+traffic[i].z*vec3(.015,.16,.4))*light*sheen;
  }
 }
 ALBEDO=mix(tar,haze,fog*.86);
}
