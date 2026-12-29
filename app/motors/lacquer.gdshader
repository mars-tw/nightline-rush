shader_type spatial;
render_mode unshaded,cull_disabled;
#include "res://motors/film.gdshaderinc"
#include "res://motors/rain36.gdshaderinc"
uniform vec3 pigment:source_color=vec3(.7,.3,.02);
uniform sampler2D studio:source_color,filter_linear_mipmap,repeat_disable;
uniform vec3 horizon=vec3(.55,.5,3.8);
uniform vec3 air:source_color=vec3(.34,.46,.61);
uniform float gloss=.86;
uniform float metal=.5;
uniform float enamel=0.;
uniform float lamp=0.;
uniform float glazing=0.;
uniform float weave=0.;
uniform float race=0.;
uniform float travel=0.;
uniform vec4 light_bank=vec4(.24,.58,.95,0.);
uniform float covered=0.;
uniform int part=0;
uniform bool clay=false;
uniform sampler2D tail_map:source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D tail_nrm:filter_linear_mipmap_anisotropic,repeat_disable;
uniform float street=0.;
varying vec3 car_x;
varying vec3 car_y;
uniform sampler2D brdf : filter_linear, repeat_disable;
uniform vec3 caliper_color:source_color=vec3(.7,.02,.01);
uniform float patch_length=.087;
uniform float disc_heat=0.;
uniform vec3 signature : source_color=vec3(.7,.7,.82);
// 引擎蓋頭燈：這個範圍裡的燈具往下貼回車殼
uniform float sink=0.;
uniform vec3 lamp_low;
uniform vec3 lamp_high;
uniform vec3 lamp_slope;
// 比賽時收掉的除霧線：z、最低 y、最高 y
uniform int wire_count=0;
uniform vec3 wires[12];
varying float spindle_y;
varying vec3 local_pos;
varying float depth;
void vertex(){
 if(sink>0.){
  vec3 at=vec3(abs(VERTEX.x),VERTEX.yz);
  if(all(greaterThanEqual(at,lamp_low))&&all(lessThanEqual(at,lamp_high))&&at.y>=dot(lamp_slope,vec3(at.x,at.z,1.)))VERTEX.y-=sink;
 }
 for(int i=0;i<wire_count;i++){
  if(abs(VERTEX.z-wires[i].x)<.007&&VERTEX.y>wires[i].y&&VERTEX.y<wires[i].z){VERTEX=vec3(0.,.5,0.);break;}
 }
 local_pos=VERTEX;
 car_x=normalize(MODEL_MATRIX[0].xyz);car_y=normalize(MODEL_MATRIX[1].xyz);
 spindle_y=(MODEL_MATRIX*vec4(VERTEX,0.)).y;
 // Preserve the loaded radius at the contact centre. Flatten only the bottom arc in world space.
 if((part==1 || (part==16 && UV.x<.046)) && spindle_y<-.30){
  float rad=length(VERTEX.yz);
  float falloff=smoothstep(.32,.353,rad);
  float sag=patch_length*patch_length/0.710;
  float blend=1.-smoothstep(sag*.22,sag*1.9,.355+spindle_y);
  VERTEX-=vec3(MODEL_MATRIX[0].y,MODEL_MATRIX[1].y,MODEL_MATRIX[2].y)*max(0.,spindle_y+.355)*blend*falloff;
  VERTEX.x*=1.+(.022+patch_length*.072)*blend;
 }
 depth=length((MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz);
}
float line_gloss(float u,float size){
 float s=min(size,.85/max(fwidth(u),.00001));
 return exp(-abs(u)*s)*sqrt(s/size);
}
float grain(vec3 p){
 vec3 q=fract(floor(p)*vec3(.1031,.1030,.0973));
 q+=dot(q,q.yxz+33.33);
 return fract((q.x+q.y)*q.z);
}
void fragment(){
 vec3 n=normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz);
 vec3 eye=normalize((INV_VIEW_MATRIX*vec4(VIEW,0.)).xyz);
 n*=mix(-1.,1.,step(0.,dot(n,eye)));
 vec4 tail=vec4(0.,0.,0.,1.);
 vec4 relief=vec4(.5,.5,0.,1.);
 if(part==17){
  tail=texture(tail_map,UV);
  relief=texture(tail_nrm,UV);
  n=normalize(n+car_x*(.5-relief.r)*1.05+car_y*(.5-relief.g)*1.05);
 }
 vec3 r=reflect(-eye,n);
 float ndv=clamp(dot(eye,n),0.,1.);
 float fresnel=pow(1.-ndv,4.);
 float u=horizon.y+atan(r.x,-r.z)/horizon.z;
 float v=clamp(horizon.x-asin(clamp(r.y,-.99,.99))*.69,.01,.98);
 vec2 uv=vec2(1.-abs(mod(u,2.)-1.),v);
 vec3 env=textureLod(studio,uv,.74+(1.-gloss)*4.75).rgb;
 vec3 p=local_pos;
 float key=clamp(dot(n,normalize(vec3(-.52,.71,-.21))),0.,1.);
 float warm=clamp(dot(n,normalize(vec3(.62,.28,.48))),0.,1.);
 float top=clamp(n.y*.5+.5,0.,1.);
 float shoulder=smoothstep(.27,.86,p.y);
 float shade=mix(.42,1.,smoothstep(.045,.58,p.y));
 vec3 color=marked_paint(wrap_ink(pigment,p),p);
 if(weave>.0){
  vec2 st=(p.xz+vec2(p.y*.54,p.y))*112.;
  color*=.79+.24*sin((st.x+st.y)*3.14159)*cos((st.x-st.y)*1.57);
 }
 float period=mix(20.,8.,covered);
 float along=mod(travel+period*.5-p.z*.9,period)-period*.5;
 float reach=race*exp(-abs(along)*.31);
 vec3 skylight=vec3(.53,.71,1.)*(.06+.63*top*top+.24*key);
 vec3 sunset=vec3(1.,.65,.37)*(.11+.39*warm*warm);
 float clear=gloss*gloss;
 float canopy=mix(1.,.27,covered);
 vec3 base=color*(skylight+sunset)*shade*canopy*mix(.82,.55,race);
 base+=color*(.04+reach*.20)*(.32+.68*top);
 float flake=pow(max(0.,dot(eye,reflect(-normalize(vec3(-.4,.6,.65)),n))),18.);
 base+=color*clear*(.023+.07*shoulder+.22*flake);
 float a=abs(r.y-.21+.08*r.x);
 float b=abs(r.y-.63-.12*r.z);
 vec3 stripe=vec3(.68,.83,1.)*(line_gloss(a,18.)*.22+line_gloss(a,130.)*.59+line_gloss(b,46.)*.37);
 float lamps=abs(mod(travel-p.z*1.3+r.z*5.6+period*.5,period)-period*.5);
 vec3 overhead=vec3(1.,.85,.62)*(line_gloss(lamps,2.3)*.82+line_gloss(lamps,18.)*2.3);
 stripe+=race*overhead*smoothstep(.41,.85,r.y);
 stripe+=vec3(.39,.69,1.)*line_gloss(r.y-.095,48.)*.39;
 vec3 reflection=env*(.30+.7*canopy)*(1.2+.8*glazing)+stripe*(.34+.57*metal);
 float critical=clear*(.25+.42*metal+.55*fresnel);
 float skyward=smoothstep(-.12,.21,r.y);
 vec3 finish=base+reflection*critical+clear*fresnel*vec3(.10,.17,.29);
 finish+=vec3(.11,.155,.205)*clear*skyward*(.4+.6*metal)*(.11+.76*shoulder);
 finish*=mix(.64,1.,smoothstep(.10,.68,p.y)+.24*top);
 // Two long light banks, plus the colours of the actual circuit in the reflected sky.
 float bank=r.y-.47+.21*r.x-.086*r.z;
 float box=line_gloss(bank,22.)*.51+line_gloss(bank-.025,102.)*.72;
 float rail=line_gloss(r.y+.04-.14*r.x,47.);
 float contour=pow(1.-ndv,3.);
 vec3 cool=vec3(.64,.798,1.);
 vec3 gold=vec3(1.,.733,.46);
 // A ceiling panel and two wall strips reflected by the curved clearcoat.
 float span=r.y+.116*r.x-.093*r.z;
 float panel_top=smoothstep(.045,.104,span)*(1.-smoothstep(.144,.161,span));
 float strip_edge=line_gloss(span-.15,110.);
 float gradient=smoothstep(.17,.55,span)*(1.-smoothstep(.55,.78,span));
 vec3 studio_lights=(cool*(box+.57*panel_top+strip_edge*.69+.24*gradient)+gold*.37*rail)*(1.-race);
 if(glazing>.0){
  vec3 tint=mix(vec3(.002,.004,.009),vec3(.009,.017,.032),top);
  vec3 coated=env*vec3(.26,.34,.46)*canopy+stripe*.18+studio_lights*.34;
  finish=tint+coated*(.31+.83*fresnel)+cool*(.005+.08*contour);
  finish*=.5+.5*smoothstep(.61,1.16,p.y);
 }
 if(enamel>.5){
  // Metallic base, pearl flake, and an untinted, much narrower clear coat.

  vec2 lut=texture(brdf,vec2(ndv,clamp(.13+(1.-gloss)*.38,.095,.45))).rg;
  float film=clamp(.042*lut.x+lut.y,.038,.94);
  float baked=part==17?clamp(tail.r*1.55,.10,1.):clamp(UV.y,.40,1.);
  float sky=smoothstep(-.04,.23,r.y);
  float lip=line_gloss(r.y-.08+.055*r.z,32.);
  float side=pow(max(dot(r,normalize(vec3(-.76,.37,.50))),0.),62.);
  float panel=smoothstep(.14,.95,p.y);
  float high=smoothstep(.28,.98,n.y);
  float sweep=exp(-pow(abs(p.y-.49-.07*sin(p.z*2.05))/.207,2.));
  vec3 irradiance=mix(vec3(.145,.154,.195),vec3(.87,.956,1.1),.22+.48*panel+.3*high);
  irradiance+=key*vec3(.103,.125,.17)+warm*vec3(.2,.135,.075);
  vec3 metallic=color*irradiance*mix(.33,1.,canopy)*shade;
  metallic+=color*(.035*panel+.093*reach+.09*ink_settings.y)*canopy;
  float fleck=grain(p*525.);
  float fade=1.-smoothstep(.00065,.0038,length(fwidth(p)));
  metallic+=sqrt(color)*(.097*flake+.031*lip+.049*pow(fleck,6.)*fade)*shoulder;
  float envshade=smoothstep(-.15,.6,r.y);
  metallic*=mix(.44,1.06,envshade)*(1.-.26*sweep*(1.-high));
  metallic*=.82+.18*high;
  metallic+=color*.13*ink_settings.y*sweep*canopy;
  vec3 scenery=env*(.38+.69*sky)*canopy;
  vec3 coat=scenery*(.31+.74*film)+stripe*(.23+.38*film)+studio_lights*(.19+.32*film);
  coat+=vec3(.64,.798,1.)*(.09*lip+.124*contour)*canopy+gold*side*.52*canopy;
  coat+=cool*(.01+.138*contour)*shoulder*(1.-race)*sky;
  coat+=cool*line_gloss(span-.62,14.)*.165*canopy;
  coat+=mix(cool,gold,.42+.38*r.x)*.046*line_gloss(span+.32,6.8)*canopy;
  coat+=cool*.30*pow(max(dot(r,normalize(vec3(.25,.63,-.71))),0.),94.)*canopy;
  // A moving sequence of paired luminaires bends around the fender and the shoulder line.
  float drop=light_bank.w;
  float reflection_band=r.y-.13+.092*r.x+.068*r.z;
  float passing=abs(fract((travel-1.31*p.z+5.4*r.z)/24.+.5)-.5);
  float edge=line_gloss(reflection_band,29.)+line_gloss(reflection_band+.031,134.)*.48;
  vec3 tube=mix(vec3(1.,.48,.18),light_bank.rgb,smoothstep(-.35,.32,r.x));
  float railPower=.42+.5*drop;
  coat+=tube*edge*(.078+race*railPower*(.11+.62*exp(-passing*12.)))*(.52+.48*film);
  coat+=cool*line_gloss(bank+.18,78.)*(.042+high*.057+drop*.075);
  metallic*=1.-.126*drop;
  float sky_visibility=mix(.32,1.,baked);
  vec3 edge_light=mix(cool,gold,.44+.37*r.x)*film*sky*canopy*.28;
  finish=metallic*(1.-.73*film)*baked+(coat+edge_light)*mix(.38,1.02,shoulder)*mix(1.,.72,high)*sky_visibility;
 }else if(part==0){
  finish*=mix(1.,clamp(UV.y,.42,1.),.70);
 }
 if(enamel>.5&&race>.5){
  // 比賽時的車漆：暗部壓深、顏色加飽和，亮的只留反光
  float tone=dot(finish,vec3(.3,.5,.2));
  finish=max(vec3(0.),mix(vec3(tone),finish,1.34))*mix(.34,.96,smoothstep(.04,.62,tone));
  finish+=max(vec3(0.),env-vec3(.10))*(.10+.75*fresnel)*canopy*smoothstep(-.10,.35,r.y);
  // 近車清漆層。地平線的反射跟車走，較近的窗與招牌隨車身曲率掃過。
  if(depth<18. && covered<.5){
   float wet=light_bank.w;
   float facing=dot(car_x,r);
   float station=travel-p.z+facing*2.6;
   float offset=mix(.07,.24,street);
   float around=u+facing*.085+station*offset*.057;
   vec2 pane_uv=vec2(1.-abs(mod(around,2.)-1.),clamp(v+.105*shoulder,.03,.97));
   vec3 panes=textureLod(studio,pane_uv,1.95-wet*.86).rgb;
   float horizon_gloss=1.-smoothstep(.045,.48,abs(r.y-.105));
   float coat_gloss=gloss*(.24+.76*shoulder)*(.33+.67*fresnel);
   float strength=coat_gloss*(.30+.56*wet)*(1.-smoothstep(9.,18.,depth));
   vec3 highlights=panes*(.62+1.8*horizon_gloss)+max(panes-.25,vec3(.0))*.86;
   finish+=highlights*strength+light_bank.rgb*strength*.12*horizon_gloss;
  }
  if(street>.5){
   // 兩側招牌的顏色掃過車身：每 13 公尺換一塊，左右不同
   float mark=(travel-p.z)/13.;
   vec3 lit=vec3(0.);
   for(int i=0;i<2;i++){
    float side=i==0?-1.:1.;
    float at=mark+(i==0?.0:.5);
    float id=floor(at);float mid=1.-abs(fract(at)*2.-1.);
    float pick=fract(sin(id*12.9898+side*4.1)*43758.5);
    vec3 neon=pick<.28?vec3(1.,.16,.07):(pick<.5?vec3(1.,.68,.26):(pick<.68?vec3(.12,.9,.45):(pick<.84?vec3(.25,.55,1.):vec3(1.,.35,.75))));
    vec3 wx=normalize(vec3(car_x.x,0.,car_x.z))*side;
    float face=max(0.,dot(n,normalize(wx+vec3(0.,.35,0.))));
    float glint=pow(max(0.,dot(r,normalize(wx+vec3(0.,.30,0.)))),18.);
    lit+=neon*mid*(face*face*.09*(.25+color)+glint*.60);
   }
   finish+=lit*canopy*smoothstep(.05,.4,p.y);
  }
 }
 if(badge_center.w>4.5){
  vec3 satin=color*(.48+.28*top+.13*warm+.16*key)*mix(.63,1.,canopy);
  finish=mix(finish,satin,.64-.22*fresnel);
 }
 if(glazing>.5 && race>.5)finish=clear_film36(finish,p,r,n,env,ndv,.72,light_bank.w,street,travel,covered,depth);
 if(enamel>.5 && race>.5)finish=clear_film36(finish,p,r,n,env,ndv,gloss,light_bank.w,street,travel,covered,depth);
 if(part==17){
  // 車尾細節（碳纖、柵網、燈筒）都在貼圖裡，光和反射跟著賽道走
  vec3 light=vec3(.46,.52,.64)+vec3(.30,.35,.42)*top+vec3(.40,.31,.21)*warm+vec3(.95,.80,.58)*reach*.45;
  vec3 detail=tail.rgb*light*.80*mix(.42,1.,canopy)+(env*.62+stripe*.30+cool*.18*contour)*(.05+.95*fresnel+.10*relief.a)*mix(.22,1.,relief.a)*canopy*smoothstep(-.35,.25,r.y);
  detail=mix(detail,tail.rgb*vec3(1.15,.42,.42)*(.42+lamp*.92)+vec3(.30,.10,.05)*max(lamp-1.,0.),relief.b);
  float lip_polish=relief.a*(1.-relief.b)*canopy;
  detail+=lip_polish*(.16*signature*contour+cool*.28*box+gold*.19*rail);
  detail+=relief.b*(vec3(.39,.083,.029)*(box+.27*contour));
  finish=mix(detail,finish,smoothstep(.35,.65,tail.a));
 }
 int wheel=part==16?int(round(UV.x*32.)):part;
 if(wheel>=1&&wheel<=7){
  // Wheel geometry is local to the axle. Light must follow gravity, never spin with a spoke.
  float rad=length(p.yz);
  float ground=smoothstep(-.354,-.195,spindle_y);
  float arch=1.-smoothstep(.172,.37,spindle_y)*.69;
  float ao=(.19+.81*ground)*arch*mix(.52,1.,canopy);
  float soft=.26+.49*key+.28*warm+.22*top;
  vec3 sheen=(env*.43+cool*(box*.73+.64*rail)+stripe*.31)*canopy;
  if(wheel==1){
   float rib=smoothstep(.256,.305,rad)*(1.-smoothstep(.316,.335,rad));
   float shoulder_band=line_gloss(rad-.322,123.);
   float bead=line_gloss(rad-.278,435.)+line_gloss(rad-.315,540.);
   float rubber=.006+.007*soft+.003*grain(p*411.);
   finish=(vec3(.81,.86,1.)*rubber*(.77+.21*rib)+cool*(.046*contour+.011*box+.014*shoulder_band+.009*bead))*ao;
   float raised=line_gloss(rad-.302,510.)+line_gloss(rad-.324,540.);
   finish+=vec3(.036,.043,.052)*ao*(.3+.64*top)*raised;
  }else if(wheel==2){
   float radial=smoothstep(-.19,.162,spindle_y);
   float cut=.67+.10*sin(rad*1580.)*(1.-smoothstep(.0006,.003,fwidth(rad)));
   finish=(vec3(.082,.086,.095)*cut*(.45+.74*radial)+sheen*.034)*ao;
   float rotor=smoothstep(.107,.116,rad)*(1.-smoothstep(.18,.194,rad));
   float drill=abs(fract(atan(p.y,p.z)*3.82+rad*18.)-.5);
   float holes=(1.-smoothstep(.021,.083,drill))*line_gloss(rad-.152,215.)*(1.-smoothstep(.004,.023,fwidth(rad)));
   finish+=rotor*ao*vec3(.145,.159,.17)*(.39+.45*key+.34*line_gloss(r.y-.12,12.));
   finish*=1.-.77*holes;
   finish*=.52+.48*(1.-smoothstep(.136,.191,rad));
   // 高溫從外緣的摩擦帶向內擴散，通風孔、輪轂保留暗部。
   float annulus=smoothstep(.102,.146,rad)*(1.-smoothstep(.175,.198,rad));
   vec3 iron=mix(vec3(.86,.022,.006),vec3(2.35,.31,.032),disc_heat*disc_heat);
   finish+=iron*disc_heat*annulus*(.57+.59*cut)*(1.-.94*holes);
  }else if(wheel==7){
   finish=vec3(.002,.002,.003)*ao;
  }else{
   float matte=wheel==5?.12:(wheel==6?.26:1.);
   float rimshine=(wheel==4?.78:.53)*matte;
   float keyline=pow(clamp(.52+.48*r.y,0.,1.),3.);
   float roll=.44+.41*smoothstep(-.15,.21,spindle_y)+.115*sin(spindle_y*19.);
   float polish=wheel==6?1.76:(wheel==5?.19:.29+.82*keyline);
   vec3 metalcolor=wheel==5?vec3(.021,.024,.034):(wheel==6?caliper_color:pigment);
   if(part!=16)metalcolor=pigment;
   vec3 keypaint=metalcolor*soft*polish;
   vec3 polish_env=cool*.38*line_gloss(span-.11,8.)+gold*.24*line_gloss(r.y+.48,6.);
   finish=(keypaint+(sheen+polish_env)*rimshine+cool*contour*.15*matte)*ao*roll;
   float burnish=line_gloss(rad-.256,185.)+.62*line_gloss(rad-.249,270.);
   finish+=ao*matte*(cool*.33*burnish+gold*.21*line_gloss(r.y-.19-.15*r.x,51.))*roll;
   // The lock, bolt heads and backs of the spokes are separate surfaces.
   // Their polished bevels pick up the livery while the tyre stays matte.
   float hub=1.-smoothstep(.026,.074,rad);
   float side_cut=pow(max(0.,1.-abs(dot(n,car_x))),2.);
   if(wheel==4){
    vec3 edge_metal=mix(cool,mix(signature,gold,.22),hub);
    finish+=ao*edge_metal*(.18+.36*keyline+.44*side_cut)*(.26+.74*hub);
   }else if(wheel==3){
    finish+=ao*(.21*signature*side_cut+.14*cool*contour)*(.5+.5*roll);
   }else if(wheel==6){
    finish+=ao*(.32*cool*box+.28*gold*keyline)*(.18+.82*side_cut);
   }
   if(wheel==5||wheel==6)finish+=vec3(.34,.043,.008)*disc_heat*disc_heat*ao;
  }
 }else if(part>=8&&part<=14){
  // Smoked bezel, cold optical glass, warm die, and a separate deep red stop-light housing.
  float sparkle=pow(max(0.,dot(r,normalize(vec3(.19,.64,-.74)))),24.);
  float glint=box*.35+sparkle*.73+rail*.24;
  vec3 antireflex=mix(vec3(.11,.42,.74),vec3(.57,.26,.78),contour);
  float core=pow(max(0.,dot(eye,reflect(-normalize(vec3(.42,.43,-1.)),n))),31.);
  if(part==8)finish=vec3(.009,.021,.051)+antireflex*(.17+.39*contour)+cool*(.64*glint+.91*core)+env*.32;
  if(part==9)finish=vec3(.004,.009,.017)+cool*(.147*glint+.069*contour)+env*.16+signature*(.07*top+.13*core);
  if(part==10)finish=pigment*(.076+.19*top)+cool*(glint*.78+core*.92)+env*.33;
  if(part==11)finish=vec3(.111,.002,.005)*(.6+top)+gold*glint*.15+env*.031;
  if(part>=12){
   float face=abs(dot(n,eye));
   float power=lamp*(.51+.82*face*face);
   if(part==12){
    finish=vec3(1.,.024,.031)*power+vec3(.15,.001,.004);
    float lens=.5+.5*cos(p.x*94.+p.y*7.);
    float diode=mix(.72,1.,lens*(1.-smoothstep(.005,.04,length(fwidth(p)))));
    finish*=diode;
    finish+=vec3(.17,.121,.062)*max(power-1.,0.)+vec3(.13,.019,.007)*glint;
   }else{
    float gain=part==13?2.93:1.87;
    finish=pigment*(power*gain)+cool*(glint*.31+.17*contour);
    if(part==14)finish+=signature*(.17+.31*contour)*power;
   }
  }
 }else if(part==15){
  finish=pigment*(.44+.14*top)*smoothstep(-.355,-.18,spindle_y)*canopy;
 }else if(part==18&&p.z<-.85){
  // Recessed intake vanes catch grazing light beneath the bumper.
  finish=vec3(.004,.006,.009)+(.022*env+cool*.033*contour+signature*.026*box)*canopy;
 }else if(lamp>0.&&part!=17)finish+=pigment*lamp;
 // Preserve colour below mid-grey, then taper specular peaks instead of clipping to white.
 vec3 peak=max(finish-vec3(.49),vec3(0.));
 finish=min(finish,vec3(.49))+peak/(1.+1.96*peak);
 if(clay)finish=vec3(.67,.69,.71)*(.19+.32*key+.24*warm+.22*top)*clamp(UV.y,.38,1.)+.07*contour;
 float mist=race*(1.-exp(-max(depth-12.,0.)*.0048));
 ALBEDO=mix(finish,air,mist*.91);
}
