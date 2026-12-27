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
uniform vec2 instruments=vec2(0.0);
uniform vec4 light:source_color=vec4(1.0);

void fragment(){
	vec2 uv=UV;
	// Keep the full roof edge and reveal more of the road during a race.
	// The showroom uses the entire uncut cockpit, including the gear gate.
	if(driving){
		float scale=clamp(aspect_gain,0.85,1.13);
		float top=0.60;
		uv.y=uv.y<top?uv.y*dash_top/top:dash_top+(uv.y-top)/scale;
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
			float a=(left?instruments.x:instruments.y)*4.42;
			vec2 probe=mat2(vec2(cos(a),-sin(a)),vec2(sin(a),cos(a)))*offset;
			vec2 ref=(dial.xy+probe)/vec2(1672.0,941.0);
			float edge=smoothstep(5.0,9.0,dist)*(1.0-smoothstep(dial.z-1.0,dial.z+1.0,dist));
			float previous=step(0.0,dot(offset,hand))*(1.0-smoothstep(3.0,7.0,abs(dot(offset,across))));
			float next_hand=step(0.0,dot(probe,hand))*(1.0-smoothstep(3.0,7.0,abs(dot(probe,across))));
			vec2 face=(dial.xy+hand*dist+across*9.0)/vec2(1672.0,941.0);
			skin.rgb=mix(skin.rgb,texture(TEXTURE,face).rgb,previous*edge);
			skin.rgb=mix(skin.rgb,texture(TEXTURE,ref).rgb,next_hand*edge);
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
	COLOR=vec4(skin.rgb*light.rgb,skin.a);
}
