// SPDX-License-Identifier: AGPL-3.0-only
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D helicopter:source_color,filter_linear_mipmap,repeat_disable;
uniform sampler2D fireworks:source_color,filter_linear_mipmap,repeat_disable;
uniform sampler2D flash:source_color,filter_linear_mipmap,repeat_disable;
uniform float race_time;
varying vec2 sheet;
varying vec2 frame_data;

// 以賽事時間選格。直升機旋翼有六個相位，煙火九格依序從引爆到落火。
void vertex(){
 float t=race_time;
 float tag=UV2.x;
 float seed=UV2.y;
 sheet=UV;
 frame_data=vec2(1.,1.);
 if(tag<.5){
  float delay=fract(t*.88+seed);
  frame_data.x=(1.-smoothstep(.012,.108,delay))*smoothstep(0.,.009,delay);
 }else if(tag<1.5){
  float n=mod(floor(t*18.),6.);
  sheet=(vec2(mod(n,2.),floor(n*.5))*512.+vec2(7.,53.)+UV*vec2(498.,406.))/vec2(1024.,1536.);
 }else{
  float phase=fract(t*.65+seed);
  float n=floor(phase*9.);
  sheet=(vec2(mod(n,3.),floor(n/3.))*400.+vec2(31.,21.)+UV*392.)/1254.;
  frame_data.x=1.-smoothstep(.91,1.,phase);
  frame_data.y=seed;
 }
}

void fragment(){
 vec4 pixel;
 if(UV2.x<.5){
  pixel=texture(flash,sheet)*vec4(2.3,2.9,3.1,1.);
 }else if(UV2.x<1.5){
  pixel=textureLod(helicopter,sheet,1.5);
  pixel.rgb*=1.17;
 }else{
  pixel=textureLod(fireworks,sheet,1.5);
  pixel.rgb=2.4*mix(pixel.rgb,pixel.brg,frame_data.y);
  pixel.a*=1.28;
 }
 ALBEDO=pixel.rgb;
 ALPHA=min(1.,pixel.a*frame_data.x);
}
