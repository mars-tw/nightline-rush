shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
uniform sampler2D studio : source_color,filter_linear_mipmap,repeat_disable;
uniform float show_cabin=0.;
void fragment(){
	vec3 n=normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz);
	vec3 eye=normalize((INV_VIEW_MATRIX*vec4(VIEW,0.)).xyz);
	vec3 r=reflect(-eye,n);
	float edge=pow(clamp(1.-abs(dot(n,eye)),0.,1.),3.);
	float u=.5+atan(r.x,-r.z)/3.8;
	vec2 sky=vec2(1.-abs(mod(u,2.)-1.),clamp(.55-.58*r.y,.02,.98));
	vec3 studio_reflection=textureLod(studio,sky,1.25).rgb;
	float strip=exp(-abs(r.y-.46+.215*r.x)*38.);
	vec3 sheen=studio_reflection*vec3(.34,.46,.57)+vec3(.42,.63,.94)*strip;
	ALBEDO=vec3(.007,.014,.031)+sheen*(.39+.66*edge);
	ALPHA=mix(.64,.13,show_cabin)+.31*edge;
}
