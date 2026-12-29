// SPDX-License-Identifier: AGPL-3.0-only
shader_type canvas_item;
render_mode unshaded;

uniform int trim_id;
uniform vec3 left_dial;
uniform vec3 right_dial;
uniform vec2 left_hand;
uniform vec2 right_hand;
uniform float dash_top=0.49;
uniform float aspect_gain=1.0;
uniform bool driving=false;
// Face bottom in the art, vertical magnification, lateral correction, centre.
uniform vec4 cluster=vec4(.80,1.,.0,.43);
uniform vec2 instruments=vec2(0.0);
uniform vec4 light:source_color=vec4(1.0);
uniform sampler2D hardware:source_color,filter_linear,repeat_disable;
uniform sampler2D water:filter_linear_mipmap,repeat_enable;
uniform sampler2D rivulets:filter_linear,repeat_enable;
// Wetness, flow, wiper motor phase, air speed. All stop on pause.
uniform vec4 rain37=vec4(0.);

// The blade and arm are separate components. The arm drives the hinge;
// the rubber yields in the opposite direction on the return stroke.
// Coordinates use the mildly foreshortened plane of the windscreen.
vec4 wiper(vec2 delta, float phase, float stroke, inout float coverage){
	float motor=phase*6.2831853;
	float progress=.5-.5*cos(motor);
	float angle=.07+stroke*progress;
	vec2 axis=vec2(cos(angle),-sin(angle));
	vec2 arm=vec2(dot(delta,axis),dot(delta,vec2(-axis.y,axis.x)));
	float reach=.283+.009*progress;
	float radius=length(delta);
	if(radius<.55&&delta.y<0.){
		float bearing=atan(-delta.y,delta.x);
		// Time since the rubber last crossed this point, either direction.
		float along=(bearing-.07)/stroke;
		float outbound=acos(clamp(1.-2.*along,-1.,1.))/6.2831853;
		float elapsed=min(fract(phase-outbound),fract(phase+outbound));
		float edge=smoothstep(.047,.064,radius)*(1.-smoothstep(.510,.526,radius));
		edge*=smoothstep(-.015,.01,along)*(1.-smoothstep(.985,1.015,along));
		coverage=min(coverage,mix(1.,smoothstep(.015,.59,elapsed),edge));
	}
	vec4 metal=vec4(0.);
	if(arm.x>-.018&&arm.x<reach+.023&&abs(arm.y)<.024){
		float u=arm.x/reach;
		vec2 a=vec2(82.+1322.*u,911.-31.*u+arm.y*4240.);
		if(a.x>0.&&a.x<1536.)metal=texture(hardware,a/vec2(1536.,1024.));
	}
	vec2 blade=arm-vec2(reach,0.);
	blade.y+=blade.x*(.021+.046*sin(motor));
	blade.y+=blade.x*blade.x*(.135+.045*rain37.w);
	if(abs(blade.x)<.244&&abs(blade.y)<.036){
		vec2 b=vec2(768.,644.)+blade*vec2(3110.,3410.);
		vec4 rubber=texture(hardware,b/vec2(1536.,1024.));
		metal=mix(metal,rubber,rubber.a);
		metal.a=max(metal.a,rubber.a);
	}
	return metal;
}

vec4 windshield(vec2 uv){
	float retained=1.;
	vec2 p=(uv-vec2(.205,.605))*vec2(1.30,1.);
	vec4 driver=wiper(p,rain37.z,1.73,retained);
	vec4 passenger=wiper(p-vec2(.43,.012),rain37.z,1.58,retained);
	vec4 rubber=driver.a>passenger.a?driver:passenger;
	// Stationary beads pool into meandering vertical streaks. Reflected
	// highlights come from the same normal map used on the painted body.
	vec2 st=uv*vec2(1.34,.60);
	vec2 slope=texture(water,st).rg*2.-1.;
	float depth=smoothstep(.085,.57,length(slope));
	float glint=clamp(dot(slope,vec2(-.59,.93)),0.,1.);
	vec2 trail=uv*vec2(7.9,1.05)-vec2(0.,rain37.y*.19);
	trail.x+=(uv.x-.49)*rain37.w*uv.y*.18+slope.x*.015;
	float streak=texture(rivulets,trail).a;
	float wet=rain37.x*retained*(depth*(.32+.44*glint)+streak*.70);
	vec3 pearl=mix(vec3(.078,.15,.21),vec3(.88,.96,1.),glint+streak*.24);
	float alpha=clamp(wet,0.,.77)*(1.-rubber.a);
	float opacity=alpha+rubber.a;
	return vec4((pearl*alpha+rubber.rgb*rubber.a)/max(opacity,.001),opacity);
}

void fragment(){
	vec2 uv=UV;
	// Keep the full roof edge and reveal more of the road during a race.
	// The showroom uses the entire uncut cockpit, including the gear gate.
	if(driving){
		float top=.565;
		float end=top+(cluster.x-dash_top)*cluster.y;
		float dx=uv.x-cluster.w;
		float extent=dx<0.?cluster.w:1.-cluster.w;
		uv.x+=dx*cluster.z*(1.-abs(dx)/extent)*smoothstep(.36,top,uv.y);
		if(uv.y<top)uv.y*=dash_top/top;
		else if(uv.y<end)uv.y=dash_top+(uv.y-top)/cluster.y;
		else uv.y=cluster.x+(uv.y-end)*(1.-cluster.x)/(1.-end);
	} else {
		float end_face=1.0-0.20*min(1.20,aspect_gain);
		float start_face=max(0.22,end_face-(0.80-dash_top)*aspect_gain);
		end_face=start_face+(0.80-dash_top)*aspect_gain;
		if(uv.y>0.063&&uv.y<start_face)uv.y=0.063+(uv.y-0.063)*(dash_top-0.063)/(start_face-0.063);
		else if(uv.y>=start_face&&uv.y<end_face)uv.y=dash_top+(uv.y-start_face)/aspect_gain;
		else if(uv.y>=end_face)uv.y=0.80+(uv.y-end_face)*0.20/(1.0-end_face);
	}
	vec2 px=uv*vec2(1672.0,941.0);
	vec4 skin=texture(TEXTURE,uv);
	skin.a=smoothstep(0.13,0.90,skin.a);
	if(driving&&trim_id<4&&px.y>515.0&&px.y<755.0){
		bool left=px.x<(left_dial.x+right_dial.x)*0.5;
		vec3 dial=left?left_dial:right_dial;
		vec2 hand=left?left_hand:right_hand;
		vec2 across=vec2(-hand.y,hand.x);
		vec2 offset=px-dial.xy;
		float dist=length(offset);
		if(dist<dial.z+1.0){
			// Only resample the luminous hand. The face, hub, numbers and
			// graduations remain in the original texture coordinates.
			float speed=trim_id==0?min(1.,instruments.y*2.):instruments.y;
			float a=(left?instruments.x:speed)*4.42;
			vec2 probe=mat2(vec2(cos(a),-sin(a)),vec2(sin(a),cos(a)))*offset;
			vec2 ref=(dial.xy+probe)/vec2(1672.0,941.0);
			float edge=smoothstep(5.0,9.0,dist)*(1.0-smoothstep(dial.z-1.0,dial.z+1.0,dist));
			float previous=step(0.0,dot(offset,hand))*(1.0-smoothstep(3.0,7.0,abs(dot(offset,across))));
			float next_hand=step(0.0,dot(probe,hand))*(1.0-smoothstep(3.0,7.0,abs(dot(probe,across))));
			vec2 face=(dial.xy+hand*dist+across*9.0)/vec2(1672.0,941.0);
			skin.rgb=mix(skin.rgb,texture(TEXTURE,face).rgb,previous*edge);
			skin.rgb=mix(skin.rgb,texture(TEXTURE,ref).rgb*(trim_id==1?1.:1.38),next_hand*edge);
		}
	}
	if(driving&&trim_id>=4){
		bool violet=trim_id==4;
		vec4 window=violet?vec4(612.0,586.0,898.0,645.0):vec4(659.0,576.0,894.0,719.0);
		if(all(greaterThan(px,window.xy))&&all(lessThan(px,window.zw))){
			float cell=(px.x-window.x)/(window.z-window.x);
			skin.rgb*=mix(1.25,0.24,smoothstep(instruments.x-0.02,instruments.x+0.02,cell));
		}
	}
	vec4 interior=vec4(skin.rgb*light.rgb,skin.a);
	if(driving&&skin.a<.99&&UV.y<.65&&(rain37.x>.018||rain37.z>0.)){
		vec4 pane=windshield(UV);
		float alpha=pane.a*(1.-skin.a);
		interior=vec4((interior.rgb*skin.a+pane.rgb*alpha)/max(skin.a+alpha,.001),skin.a+alpha);
	}
	COLOR=interior;
}
