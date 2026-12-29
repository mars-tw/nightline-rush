shader_type spatial;
render_mode unshaded,cull_disabled;
uniform vec3 leather_trim : source_color;
uniform bool saddle=false;
varying vec3 upholstery;
void vertex(){
	upholstery=VERTEX;
}
void fragment(){
	vec3 n=normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz);
	vec3 view=normalize((INV_VIEW_MATRIX*vec4(VIEW,0.)).xyz);
	n*=mix(-1.,1.,step(0.,dot(n,view)));
	float edge=pow(clamp(1.-abs(dot(n,view)),0.,1.),3.);
	float side=clamp(.22+.58*n.y-.29*n.z+.19*n.x,.04,.91);
	float key=pow(max(0.,dot(reflect(-view,n),normalize(vec3(-.57,.78,-.18)))),14.);
	vec3 light=vec3(.77,.85,1.)*(.43+side)+.12;
	int region=int(round(UV.x*16.));
	vec3 dye=saddle?vec3(.29,.116,.049):vec3(.09,.119,.153);
	float grain=fract(sin(dot(floor(upholstery*1120.),vec3(.211,1.05,3.17)))*130.47);
	vec3 finish=dye*light*(.84+.16*grain)+.06*key+.08*edge;
	if(region==1)finish=vec3(.014,.022,.040)*light+.037*key+.069*edge;
	if(region==2)finish=leather_trim*light+.09*key+.14*edge;
	if(region==3)finish=vec3(.35,.405,.51)*light+.64*key+.24*edge;
	if(region==4)finish=vec3(.095,.68,.89)+.18*key;
	ALBEDO=finish*UV.y;
}
