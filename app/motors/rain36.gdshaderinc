// 街屋取用該路線已載入的圖集。只在玩家車漆上取樣，沒有第二次場景繪製。
uniform sampler2D beads36:filter_linear_mipmap,repeat_enable;
uniform sampler2D facades36:source_color,filter_linear_mipmap,repeat_disable;
uniform float block36=-1.;
uniform float hero36=0.;

vec3 clear_film36(vec3 base36, vec3 position36, vec3 reflected36, vec3 normal36, vec3 env36, float view36, float gloss36, float wear36, float street36, float travel36, float roof36, float range36){
 if(hero36<.5 || range36>12. || roof36>.5) return base36;
 float fade36=1.-smoothstep(7.,12.,range36);
 vec2 uv36=vec2(position36.x+.19*position36.z,position36.y-.85*position36.z)*.81;
 vec2 slope36=texture(beads36,uv36).rg*2.-1.;
 float rain36=smoothstep(.015,.68,wear36);
 float wet36=rain36*smoothstep(.065,.40,length(slope36));
 vec3 beam36=normalize(reflected36+vec3(slope36.xy,0.)*.67*wet36);
 float tilt36=clamp(.51-.6*beam36.y+.32*(position36.y-.66),.015,.985);
 float slide36=.021*travel36+.21*position36.x+.69*beam36.x+.24*beam36.z;
 float band36=1.-abs(mod(slide36,2.)-1.);
 vec3 world36=env36;
 if(street36>.5){
  vec2 wall36=block36<-.5 ? vec2(.247+.478*band36,.412+.254*tilt36) : vec2(.018+.957*band36,(block36+.036+.92*tilt36)/3.);
  world36=textureLod(facades36,wall36,1.84-.86*rain36).rgb;
 }
 float edge36=pow(1.-clamp(view36,0.,1.),2.);
 float rim36=(.11+.24*edge36+.10*rain36)*gloss36;
 vec3 window36=world36*(.78+smoothstep(.16,.62,max(world36.r,max(world36.g,world36.b)))*1.06);
 float height36=smoothstep(.19,.65,position36.y);
 vec3 lit36=base36+window36*rim36*height36*(.36+.64*street36);
 // 水珠上緣映天，另一側折射到較暗的漆面。
 float glint36=smoothstep(.08,.73,slope36.y-.43*slope36.x+.17*normal36.y);
 vec3 bead36=base36*.47+window36*.32+vec3(.52,.68,.92)*glint36;
 return mix(base36,mix(lit36,bead36,wet36*.83),fade36);
}
