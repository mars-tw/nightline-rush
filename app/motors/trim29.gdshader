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
uniform vec3 finish_tint : source_color;
uniform int frame_style=0;
uniform vec3 number_plate;
uniform vec3 tailpipe;
#include "res://motors/rain36.gdshaderinc"
varying vec3 rear36;
varying vec2 recess;

void vertex(){
	rear36=VERTEX;
	// Alter the shape of the existing metal lip, never the text or lamp sockets.
	int die=int(round(UV2.x*8.));
	vec3 local=VERTEX-number_plate;
	recess=vec2(0.);
	if(die==5 && abs(local.x)<.257 && abs(local.y)<.076 && abs(local.z)<.052){
		recess=vec2(1.,local.y);
		if(frame_style==1){
			VERTEX.x*=1.035;
			VERTEX.y+=local.y*.117;
		}else if(frame_style==2){
			VERTEX.x*=1.037+.50*local.y;
		}else if(frame_style==3){
			VERTEX.x*=1.026-.36*local.y;
		}
	}
	if(die==3){
		float rise=VERTEX.y-tailpipe.y;
		if(frame_style==1){
			VERTEX.z+=rise*.19;
			VERTEX.y-=rise*.13;
		}else if(frame_style==2){
			VERTEX.x+=sign(VERTEX.x)*rise*.14;
		}else if(frame_style==3){
			VERTEX.z-=rise*.18;
		}
	}
}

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
	}else if(role==3){
		// The existing UV2 bore-depth bake keeps the centre of the pipe dark.
		vec3 steel=mix(vec3(.14,.095,.115),alloy,smoothstep(.32,.94,shade));
		vec3 outer=mix(vec3(.29,.23,.63),vec3(.44,.71,.94),sky);
		if(frame_style==1)outer=vec3(.68,.44,.26);
		if(frame_style==2)outer=mix(outer,finish_tint,.33);
		float heat=smoothstep(.24,.64,shade)*(1.-smoothstep(.68,.98,shade));
		color=mix(steel,outer,heat)*shade*cover*(.19+.55*sky)+reflection*shade*(.34+.86*edge);
	}else if(role==5){
		color+=shade*(alloy*(.19+.52*sky)+reflection*(.53+edge*.56));
		if(recess.x>.5){
			vec3 frame=frame_style==0?alloy:mix(alloy,finish_tint,.68);
			color=shade*(frame*(.19+.42*sky)+reflection*(.53+edge*.66));
			color+=frame*.14*smoothstep(.052,.075,recess.y);
		}
	}else if(role==4){
		color=baked*vec3(1.28,.56,.47)*lamp+vec3(.18,.003,.002);
	}
	if(role==5)color=clear_film36(color,rear36,r,n,env,abs(dot(e,n)),.64,light_bank.w,street,travel,covered,length(VERTEX));
	float fog=1.-exp(-max(0.,length(VERTEX)-12.)*.0048);
	ALBEDO=mix(min(color,vec3(.99)),air,fog*.91);
}
