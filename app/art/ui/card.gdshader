// SPDX-License-Identifier: AGPL-3.0-only
// 首頁的出發卡：賽道實景切成斜邊，左邊壓暗放字，底下一條重點線。
shader_type canvas_item;
uniform vec2 area=vec2(580.,112.); // 卡片大小，單位是點
uniform float photo=2.5;           // 照片的寬高比
uniform float slant=22.;
uniform float rise=.52;            // 照片要露出哪個高度
uniform float rain=0.;              // 1 是下雨
uniform sampler2D drops : filter_linear_mipmap, repeat_enable;
uniform float push=0.;             // 按下去變暗
uniform vec4 key : source_color=vec4(.835,.98,.263,1.);
void fragment(){
 vec2 p=UV*area;
 float l=slant*(1.-UV.y);
 float r=area.x-slant*UV.y;
 float edge=min(p.x-l,r-p.x);
 float aa=max(fwidth(p.x),.0001);
 float shape=area.x/area.y;
 // 慢慢推近，畫面不會死死的
 float drift=1.-.035*(.5+.5*sin(TIME*.21));
 vec2 at=vec2((UV.x-.5)*drift+.5,(UV.y-.5)*drift*photo/shape+rise);
 vec3 c=texture(TEXTURE,at).rgb;
 if(rain>0.){
  // 雨天壓暗、偏冷，兩層雨一前一後往下落
  c=mix(c,vec3(dot(c,vec3(.3,.55,.15)))*vec3(.78,.94,1.12),.42)*.86;
  vec2 q=p/vec2(64.,128.);
  vec4 front=texture(drops,q*.82+vec2(-TIME*.10,-TIME*1.55));
  vec4 back=texture(drops,q*1.5+vec2(-TIME*.09+.37,-TIME*1.08));
  c=mix(c,front.rgb*1.25+.10,front.a*.62*rain);
  c=mix(c,back.rgb+.05,back.a*.34*rain);
 }
 float veil=smoothstep(.02,.58,UV.x);
 c=mix(vec3(.018,.028,.055)+c*.17,c,veil);
 c*=.90+.10*smoothstep(1.,.55,UV.y);
 float top=1.-smoothstep(.6,1.5,p.y);
 c+=vec3(.42,.52,.68)*top*.8;
 float under=smoothstep(area.y-2.6,area.y-2.,p.y)*(1.-smoothstep(.30,.62,UV.x));
 float side=(1.-smoothstep(2.6,3.4,p.x-l));
 c=mix(c,key.rgb,max(under,side));
 COLOR=vec4(c*(1.-.35*push),smoothstep(0.,aa*1.4,edge));
}
