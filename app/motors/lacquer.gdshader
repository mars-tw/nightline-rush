shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 pigment : source_color = vec3(0.8,0.1,0.04);
uniform sampler2D studio : source_color, filter_linear_mipmap, repeat_enable;
uniform float gloss=0.86;
uniform float metal=0.5;
uniform float lamp=0.0;
uniform float glazing=0.0;
uniform float weave=0.0;
uniform float race=0.0;
uniform float travel=0.;
uniform float covered=0.;
varying vec3 p;
void vertex(){p=VERTEX;}
void fragment(){
 vec3 n=normalize((INV_VIEW_MATRIX * vec4(NORMAL,0.)).xyz);
 vec3 eye=normalize((INV_VIEW_MATRIX * vec4(VIEW,0.)).xyz);
 n *= mix(-1.,1.,step(0.,dot(n,eye)));
 vec3 r=reflect(-eye,n);
 float fr=pow(1.-abs(dot(eye,n)),3.);
 vec2 uv=vec2(atan(r.z,r.x)/6.283185+0.54,0.61-0.48*r.y);
 vec3 env=textureLod(studio,uv,1.2+(1.0-gloss)*5.).rgb;
 float roof=dot(n,normalize(vec3(0.55,0.94,0.11)));
 float light=0.15+0.63*max(roof,0.)+0.19*max(n.z,0.)+0.2*max(-n.x,0.);
 float high=smoothstep(0.08,.75,p.y);
 float occlusion=mix(0.64,1.,high);
 vec3 paint=pigment;
 if(weave>0.0){
  vec2 st=(p.xz+vec2(p.y*.54,p.y))*112.;
  float twill=.5+.5*sin((st.x+st.y)*3.14159)*cos((st.x-st.y)*1.57);
  paint*=0.67+.46*twill;
 }
 vec3 outCol=paint*light*occlusion;
 float clear=gloss*gloss;
 outCol+=env*clear*(0.18+fr*1.06+glazing*.42+metal*.18);
 outCol+=vec3(.27,.47,.76)*clear*(.04+fr*.48)*smoothstep(-.22,.36,r.y);
 // Long light strips run across the car's clear coat. Reflections follow each curved panel.
 float h1=abs(r.y-.31-.08*r.x);
 float h2=abs(r.y-.74+.13*r.z);
 float h3=abs(r.x+.45+.1*r.y);
 float broad=.14*exp(-h1*10.)+.12*exp(-h2*6.);
 float streak=.87*(1.-smoothstep(.004,.039,h1))+.74*(1.-smoothstep(.011,.035,h2))+.46*(1.-smoothstep(.004,.024,h3));
 vec3 spec=vec3(.76,.86,1.)*(broad+streak)*(.25+fr*.62+.20*metal);
 spec*=smoothstep(-.28,.12,r.y);
 outCol+=spec*clear*mix(1.,.68,race);
 outCol+=clear*vec3(1.,.55,.18)*pow(max(dot(r,normalize(vec3(-.4,.15,-.9))),0.),32.)*.62;
 outCol+=pigment*clear*(.08+.41*high)*(.64+.36*sin(4.*n.y));
 if(race>0.){
  float period=mix(20.,8.,covered);
  float dist=mod(travel+period*.5-p.z+r.z*4.8,period)-period*.5;
  float band=exp(-abs(dist)*1.47);
  float overhead=exp(-abs(dist)*.38);
  outCol*=mix(.62,.24,covered)+overhead*.39;
  outCol+=gloss*gloss*band*vec3(.44,.61,.85)*smoothstep(.21,.85,r.y);
  outCol+=gloss*gloss*exp(-abs(r.y-.10)*17.)*vec3(.019,.15,.25);
 }
 if(glazing>0.)outCol=outCol*.46+vec3(.002,.006,.012);
 ALBEDO=outCol+pigment*lamp;
}
