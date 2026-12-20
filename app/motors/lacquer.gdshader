shader_type spatial;
render_mode unshaded,cull_disabled;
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
uniform float covered=0.;
varying vec3 local_pos;
varying float depth;
void vertex(){
 local_pos=VERTEX;
 depth=length((MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz);
}
float line_gloss(float u,float size){
 return exp(-abs(u)*size);
}
void fragment(){
 vec3 n=normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz);
 vec3 eye=normalize((INV_VIEW_MATRIX*vec4(VIEW,0.)).xyz);
 n*=mix(-1.,1.,step(0.,dot(n,eye)));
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
 vec3 color=pigment;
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
 if(glazing>.0)finish=mix(vec3(.004,.008,.015),reflection,.19+.46*fresnel);
 if(enamel>.5){
  // Separate tinted basecoat and dielectric topcoat. Wheel arches catch sky,
  // while the lower door skin picks up the roadway under the horizon.
  float edge=pow(1.-ndv,5.);
  float film=.042+.958*edge;
  float sky=smoothstep(-.025,.16,r.y);
  float lip=exp(-abs(r.y-.08+.055*r.z)*38.);
  float side=pow(max(dot(r,normalize(vec3(-.76,.37,.50))),0.),65.);
  vec3 layer=color*(.66+.31*smoothstep(-.5,.75,n.y))*(.62+.58*key+.34*warm);
  vec3 metallic=mix(layer,base,.52)*mix(.40,1.,canopy)*shade;
  metallic+=sqrt(color)*(.065*flake+.034*lip)*shoulder;
  vec3 scenery=env*mix(.43,1.45,sky)*canopy;
  vec3 sun=vec3(1.,.78,.49)*side*canopy;
  vec3 coat=scenery*(.35+.58*film)+stripe*(.34+.41*film)+sun*(.47+film);
  coat+=vec3(.51,.73,1.)*(.22*lip+.31*edge)*canopy;
  float profile=smoothstep(.25,.98,p.y);
  float face=clamp(.38+.62*n.y+.27*profile,.24,1.);
  vec3 falloff=mix(vec3(.37,.46,.60),vec3(1.09,1.04,1.),face);
  finish=metallic*falloff*(1.-film*.67)+coat*mix(.42,1.,shoulder);
  finish+=vec3(.78,.89,1.)*pow(max(dot(r,normalize(vec3(.25,.63,-.71))),0.),96.)*.46*canopy;
 }
 if(lamp>0.)finish+=pigment*lamp;
 float mist=race*(1.-exp(-max(depth-12.,0.)*.0048));
 ALBEDO=mix(finish,air,mist*.91);
}
