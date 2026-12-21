// SPDX-License-Identifier: AGPL-3.0-only
shader_type canvas_item;
render_mode unshaded;
void fragment(){
 vec4 raw=texture(TEXTURE,UV);
 vec3 value=max(raw.rgb,vec3(0.));
 // A gentle shoulder over the linear garage pass with a small lift for dark alloys.
 vec3 positive=pow(value,vec3(.623));
 COLOR=vec4(positive*(1.025-.033*positive),raw.a);
}
