// SPDX-License-Identifier: AGPL-3.0-only
// 濕地板上的倒影：把倒過來的車越往下糊得越開，地上的水漬決定哪裡清楚哪裡淡。
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D ground : filter_linear;
uniform vec4 crop=vec4(0.,0.,1.,1.); // 地板照片露出來的範圍
uniform float line=.58;              // 輪胎著地的高度
uniform float power=.62;
void fragment(){
 float deep=max(0.,UV.y-line);
 float fade=smoothstep(.40,.02,deep)*smoothstep(-.10,.02,UV.y-line+.09);
 // 倒影以外的地方不用算
 if(fade<.004)discard;
 vec3 water=texture(ground,crop.xy+UV*crop.zw).rgb;
 vec3 near=texture(ground,crop.xy+(UV+vec2(.004,.002))*crop.zw).rgb;
 float wet=clamp(dot(water,vec3(.5,.7,.9))*2.4,0.,1.);
 float wave=dot(near-water,vec3(1.));
 float spread=.004+deep*.17;
 vec4 raw=vec4(0.);
 float sum=0.;
 for(int i=-5;i<6;i++){
  float k=float(i)/5.;
  float w=exp(-2.2*k*k);
  raw+=texture(TEXTURE,UV+vec2(wave*.05+k*.0016,wave*.04+k*spread))*w;
  sum+=w;
 }
 raw/=sum;
 vec3 value=max(raw.rgb,vec3(0.));
 vec3 positive=pow(value,vec3(.623));
 COLOR=vec4(positive*(1.025-.033*positive),raw.a*power*fade*(.55+.45*wet));
}
