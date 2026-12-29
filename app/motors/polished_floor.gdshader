// SPDX-License-Identifier: AGPL-3.0-only
shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
uniform vec3 body_color : source_color;
uniform vec4 footprint; // half-width, half wheelbase, front and rear extensions
uniform vec2 half_track;
uniform bool mirror_pass;
uniform sampler2D contact_map : filter_linear, repeat_disable;
varying vec3 local;
void vertex(){
 local=VERTEX;
}
void fragment(){
 float w=footprint.x;
 float a=footprint.y;
 float z=local.z;
 float x=abs(local.x);
 float center=.5*(footprint.w-footprint.z);
 float half_length=a+.5*(footprint.z+footprint.w);
 if(mirror_pass){
  // A low-detail reflection of the actual mesh in the garage's rough epoxy floor.
  float y=local.y;
  float flake=fract(52.982*fract(dot(floor(FRAGCOORD.xy*vec2(.49,1.)),vec2(.06711,.00583))));
  ALBEDO=body_color*vec3(.72,.74,.84)+vec3(.015,.027,.042);
  ALPHA=(1.-smoothstep(.06,.49,y))*(.012+.048*flake);
 }else{
  vec2 box=vec2(x,abs(z-center))-vec2(w*.74,half_length*.808);
  float spread=length(max(box,vec2(0.)));
  float under=exp(-5.5*spread*spread);
  float axle=z<0.?half_track.x:half_track.y;
  vec2 patch=vec2(x-axle,abs(z)-a);
  vec2 wet=patch/vec2(.157,.22);
  float contact=texture(contact_map,abs(patch)/vec2(.32,.38)).b*.84+.16*exp(-dot(wet,wet));
  vec2 tread=patch/vec2(.174,.123);
  float core=exp(-dot(tread*tread,tread*tread));
  ALBEDO=vec3(.0014,.002,.006);
  ALPHA=min(.985,.86*under+.45*contact+.54*core);
 }
}
