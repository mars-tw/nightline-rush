// SPDX-License-Identifier: AGPL-3.0-only
// 路面倒影的鏡頭在路面底下往上看，低於路面的樓房底座和邊坡會擋住整張圖。
// 只在那個鏡頭（看不到第三層的鏡頭）把它們壓平到路面上，主畫面不受影響。
global uniform vec4 road_plane;
vec3 above_road(vec3 vertex,mat4 model,uint layers){
 if((layers&4u)!=0u)return vertex;
 float s=dot((model*vec4(vertex,1.)).xyz,road_plane.xyz)-road_plane.w;
 // 樓房有轉向：把世界座標的位移轉回模型座標（模型只有旋轉和平移，沒有縮放）
 return s<0.?vertex-(vec4(road_plane.xyz*s,0.)*model).xyz:vertex;
}
