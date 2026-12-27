// SPDX-License-Identifier: AGPL-3.0-only
// 原圖當作量測資料使用。紅色通道記錄瀝青、輪胎橡膠和縫隙的深淺，藍色偏差取出積水。
uniform sampler2D road_age : repeat_disable,filter_linear_mipmap_anisotropic;
uniform vec3 fixture;
uniform float district36;

vec4 wear36(vec3 body,vec2 st,float moisture,float shelter){
 // 依賽道和里程改變鋪面落點，對折接縫時仍保留原始取樣梯度。
 float phase=district36*1.317;
 vec2 p=vec2(.50+st.x*.084+.18*sin(.057*st.y+phase),
             .766+phase+st.y*.048+.14*sin(.068*st.y+phase));
 vec2 window=1.-abs(mod(p,vec2(2.))-1.);
 vec3 photo=textureGrad(road_age,window,dFdx(p),dFdy(p)).rgb;
 float r=photo.r;
 float stone=smoothstep(.13,.46,r);
 float fissure=1.-smoothstep(.155,.279,r);
 float water=smoothstep(.025,.078,photo.b-r)*smoothstep(.12,.72,moisture)*(1.-shelter);
 float shoulder=abs(st.x);
 float lane=1.-smoothstep(6.12,6.49,shoulder);
 // 每側的光池與路燈錯開二十公尺。雙排碼頭的兩邊同步。
 float step_m=district36==11.?20.:40.;
 float from_pole=abs(mod(st.y+step_m*.5-20.*step(st.x,0.),step_m)-step_m*.5);
 float lit=(1.-shelter)*exp(-.22*from_pole)*smoothstep(.8,5.98,shoulder);
 vec3 worn=(body+vec3(.031,.041,.061))*(.46+1.17*stone)*(1.-.81*fissure);
 worn+=fixture*lit*(.045+.14*moisture)*(.3+stone);
 vec3 sky_glint=vec3(.105,.19,.298)+fixture*(.13+.39*lit);
 worn=mix(worn,sky_glint*(.62+r),water*.82);
 return vec4(mix(body,worn,lane),water*lane);
}
