// SPDX-License-Identifier: AGPL-3.0-only
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D hardware:source_color,filter_linear,repeat_disable;

void fragment(){
	// Map the camera into the open centre of the transparent carbon bezel.
	// Its chrome lip hides the edge of the reflected image, including the
	// flared ends. Flip the live camera to put overtaking cars on their side.
	vec2 p=mix(vec2(27.0,120.0),vec2(1509.0,489.0),UV);
	vec4 rim=texture(hardware,p/vec2(1536.0,1024.0));
	float side=abs(p.x-768.);
	float cut=702.-max(0.,361.-p.y)*.43-max(0.,p.y-389.)*.65;
	bool glass=side<cut&&p.y>174.+.000018*side*side&&p.y<463.-.000026*side*side;
	if(glass){
		vec2 back=clamp((p-vec2(94.,181.))/vec2(1348.,272.),vec2(0.),vec2(1.));
		vec3 scene=texture(TEXTURE,vec2(1.-back.x,back.y)).rgb;
		vec3 reflected=scene*vec3(.91,.99,1.04)+vec3(.016,.026,.042);
		rim=vec4(mix(reflected,rim.rgb,rim.a),1.);
	}
	COLOR=rim;
}
