shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
// 跑起來的輪框：一片轉糊的圓盤，代替轉動時會變鋸齒的輪輻
uniform sampler2D sheet:source_color,filter_linear_mipmap,repeat_disable;
uniform vec2 cell;
uniform vec3 pigment:source_color=vec3(.6);
uniform vec3 air:source_color=vec3(.2,.26,.37);
uniform float disc_heat=0.;
varying float height;
varying float depth;
void vertex(){
 height=(MODEL_MATRIX*vec4(VERTEX,0.)).y;
 depth=length((MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz);
}
void fragment(){
 float a=TIME*7.;
 vec2 p=(UV-.5)*mat2(vec2(cos(a),-sin(a)),vec2(sin(a),cos(a)))+.5;
 vec4 c=texture(sheet,(cell+clamp(p,.004,.996))*vec2(.25,.5));
 float lit=mix(.30,1.15,smoothstep(-.24,.22,height));
 vec3 tone=c.rgb*(.35+pigment*1.15)*lit*1.25;
 // 轉糊的輪輻接到煞車盤的反光。沿用輪圈貼圖的明暗和透明度。
 float radius=length(UV-.5)*.60;
 float heated=smoothstep(.085,.144,radius)*(1.-smoothstep(.17,.248,radius));
 tone+=vec3(.72,.074,.006)*disc_heat*heated*(.47+.9*c.r);
 ALBEDO=mix(tone,air,(1.-exp(-max(depth-12.,0.)*.0048))*.91);
 ALPHA=c.a;
}
