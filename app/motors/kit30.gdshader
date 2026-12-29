shader_type spatial;
render_mode unshaded,cull_disabled;

// Hand-fitted blades, sills, exhaust bells and induction hardware share
// one pass. UV.x selects the finish, UV.y carries the bore's occlusion.
uniform sampler2D studio : source_color,filter_linear_mipmap;
uniform vec3 body : source_color;
uniform vec3 pin : source_color;
uniform vec3 air : source_color = vec3(.34,.46,.61);
uniform vec3 horizon=vec3(.55,.5,3.8);
uniform float covered=0.;
uniform float street=0.;
uniform float lamp=0.;

void fragment(){
	vec3 n=normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz);
	vec3 eye=normalize((INV_VIEW_MATRIX*vec4(VIEW,0.)).xyz);
	vec3 r=reflect(-eye,n);
	float edge=pow(1.-clamp(abs(dot(n,eye)),0.,1.),3.);
	float sun=clamp(.5+.5*n.y,0.,1.);
	float u=horizon.y+atan(r.x,-r.z)/horizon.z;
	vec2 at=vec2(1.-abs(mod(u,2.)-1.),clamp(horizon.x-.58*r.y,.01,.99));
	vec3 light=textureLod(studio,at,1.3).rgb;
	vec3 sky=vec3(.52,.66,.88)*(.04+.33*sun);
	vec3 spec=light*.81+sky+vec3(.32,.37,.45)*edge;
	int finish=int(round(UV.x*8.));
	vec3 enamel=body;
	float shine=.31;
	if(finish==0){
		enamel=vec3(.024,.034,.052);
		shine=.17;
	}else if(finish==2){
		enamel=pin;
		shine=.49;
	}else if(finish==3||finish==5){
		enamel=finish==3?vec3(.48,.65,.83):vec3(.81,.45,.19);
		shine=.89;
	}else if(finish==4){
		enamel=vec3(.008,.009,.013);
		shine=.012;
	}
	vec3 color=(enamel*(.21+.64*sun)+shine*spec)*clamp(UV.y,.005,1.);
	color*=1.-covered*(.66-.12*street);
	float fog=1.-exp(-max(0.,length(VERTEX)-12.)*.0048);
	ALBEDO=mix(min(color,vec3(.99)),air,fog*.91);
}
