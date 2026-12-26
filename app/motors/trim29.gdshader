shader_type spatial;
render_mode unshaded,cull_disabled;

// Same track panorama and light bank as the lacquer. The mesh supplies the
// grilles, lens and bore detail, with a single shared baked texture sheet.
uniform sampler2D sheet : source_color,filter_linear_mipmap,repeat_disable;
uniform sampler2D studio : source_color,filter_linear_mipmap,repeat_disable;
uniform vec3 alloy : source_color;
uniform vec3 air : source_color = vec3(.34,.46,.61);
uniform vec3 horizon=vec3(.55,.5,3.8);
uniform vec4 light_bank=vec4(.24,.58,.95,0.);
uniform float travel=0.;
uniform float covered=0.;
uniform float street=0.;
uniform float lamp=.72;

void fragment(){
	vec3 n=normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz);
	vec3 e=normalize((INV_VIEW_MATRIX*vec4(VIEW,0.)).xyz);
	vec3 r=reflect(-e,n);
	vec2 coord=vec2(horizon.y+atan(r.x,-r.z)/horizon.z,horizon.x-r.y*.58);
	coord=vec2(1.-abs(mod(coord.x,2.)-1.),clamp(coord.y,.01,.99));
	vec3 env=textureLod(studio,coord,1.7).rgb;
	vec3 baked=texture(sheet,UV).rgb;
	int role=int(round(UV2.x*8.));
	float shade=clamp(UV2.y,0.,1.);
	float edge=pow(1.-clamp(abs(dot(e,n)),0.,1.),2.);
	float sky=clamp(n.y*.5+.5,0.,1.);
	float cover=1.-covered*.72;
	float sweep=.5+.5*cos(travel*.31+3.2*r.x);
	vec3 reflection=(env*.76+vec3(.19,.24,.32)*sky+light_bank.rgb*(.13*street+.19*light_bank.w)*sweep)*cover;
	vec3 color=baked*(.52+.7*sky)*cover;
	if(role==1){
		color+=reflection*(.028+.13*edge);
	}else if(role==2){
		color=1.8*color+reflection*(.018+.21*edge);
	}else if(role==3||role==5){
		color+=shade*(alloy*(.19+.52*sky)+reflection*(.53+edge*.56));
	}else if(role==4){
		color=baked*vec3(1.28,.56,.47)*lamp+vec3(.18,.003,.002);
	}
	float fog=1.-exp(-max(0.,length(VERTEX)-12.)*.0048);
	ALBEDO=mix(min(color,vec3(.99)),air,fog*.91);
}
