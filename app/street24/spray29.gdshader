shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,shadows_disabled;
// jet.png 的四列煙絲，僅取密度，不取火焰顏色。
uniform sampler2D wisps:filter_linear_mipmap,repeat_disable;
void fragment(){
 float age=COLOR.r;
 float wet=COLOR.g;
 float strip=min(3.,floor(COLOR.b*4.));
 vec2 uv=vec2(.215+UV.x*.42+age*.123,(strip+.015+UV.y*.97)*.25);
 vec3 sample_rgb=texture(wisps,uv).rgb;
 float density=dot(sample_rgb,vec3(.15,.42,.43));
 float taper=smoothstep(.0,.24,min(UV.x,1.-UV.x))*smoothstep(.0,.15,min(UV.y,1.-UV.y));
 vec3 shadow=mix(vec3(.37,.43,.54),vec3(.21,.34,.47),wet);
 vec3 light=mix(vec3(.98,.91,.90),vec3(.77,.90,1.),wet);
 ALBEDO=mix(shadow,light,clamp(density*.75+.35*(1.-UV.y),0.,1.));
 ALPHA=COLOR.a*min(1.,1.66*density)*taper;
}
