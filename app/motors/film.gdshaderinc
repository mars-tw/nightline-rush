// SPDX-License-Identifier: AGPL-3.0-only
// Authored raster strips sampled in panel coordinates, before the clear coat.
// The long axis follows the front -> rear station on both doors.
uniform sampler2D artwork : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 panels = vec4(1., .8, 2.6, .0); // half-width, belt, wheelbase, row
uniform vec4 ink_settings = vec4(.0); // strength, spot inks, front overhang, hood length
// Artwork focus within a 4:1 print. Zero keeps the original driver and workshop UVs.
uniform vec2 registration = vec2(0.);
vec3 wrap_ink(vec3 paint, vec3 p) {
 if(ink_settings.x<=.0) return paint;
 float span=panels.z*.5;
 float side=abs(p.x)/panels.x;
 float belt=panels.y;
 float start=span+ink_settings.z;
 float u=.47+p.z/mix(panels.z*1.09,(belt-.065)*4.1,ink_settings.y);
 float v=.49-(p.y-(belt*.50+.072))/(belt-.045);
 bool tailored=registration.x>0.;
 if(tailored){
  // Keep subjects between the wheel openings. Use the same direction on both flanks.
  float height=clamp(belt-.11,.56,.87);
  // Roll the outside edges into the fenders, without stretching the middle of the print.
  float d=p.z/(height*4.);
  float room=mix(registration.x,1.-registration.x,step(0.,d));
  u=registration.x+d*inversesqrt(1.+d*d/(room*room));
  v=registration.y-(p.y-(belt*.50+.081))/height;
 }
 // Diagonal rolloff through the arches leaves bare paint at the bumper returns.
 float sideMask=smoothstep(.52,.694,side)*smoothstep(.092,.195,p.y);
 sideMask*=1.-smoothstep(belt-.096,belt+.07,p.y);
 float onDoor=sideMask*smoothstep(.002,.14,min(u,1.-u));
 if(tailored){
  float flank=smoothstep(.025,.156,min(u,1.-u));
  float upper=smoothstep(.0,.45,abs(p.z)/span);
  onDoor=sideMask*flank*smoothstep(.012,.096,min(v,1.-v))*(1.-.18*upper);
 }
 float deck=1.-smoothstep(.535,.76,side);
 float x=abs(p.x)/panels.x;
 float h=(p.z+start)/ink_settings.w;
 float along=(p.z+start)/(2.*start);
 float bonnet=smoothstep(.02,.25,h)*(1.-smoothstep(.78,1.,h));
 float roof=smoothstep(belt+.13,belt+.32,p.y);
 float trunk=smoothstep(span-.02,span+.24,p.z)*(1.-smoothstep(span+.62,span+1.06,p.z));
 float masks=clamp((bonnet*.93+roof*.52+trunk*.85)*deck,0.,1.);
 // Only sample trailing flourishes on upper panels; never split a face across a seam.
 vec2 topUV=vec2(.64+.306*x+.032*sin(p.z*4.),fract(.17+h*.69));
 topUV.y=mix(topUV.y,.45+.34*sin(along*11.+x*1.7),max(roof,trunk));
 vec2 hoodUV=vec2(.465-p.x*.371,1.08-1.19*h);
 if(tailored){
  // Lay the subject across the bonnet and let its trailing strokes cross the roof.
  hoodUV=vec2(registration.x-p.x/(4.*max(ink_settings.w*.78,.50)),registration.y+(.49-h)*1.09);
  topUV=vec2(.62+.30*x+.03*sin(p.z*3.),.49+.33*sin(p.z*3.+x));
  masks*=mix(1.,smoothstep(.01,.15,min(hoodUV.y,1.-hoodUV.y)),bonnet);
 }
 topUV=mix(topUV,hoodUV,ink_settings.y*(1.-smoothstep(.95,1.06,h)));
 vec2 uv=mix(topUV,vec2(u,v),smoothstep(.56,.695,side));
 uv=clamp(uv,vec2(.014,.039),vec2(.986,.961));
 uv.y=(panels.w+uv.y)*.25;
 vec3 ink=texture(artwork,uv).rgb;
 if(tailored){
  float printCoverage=max(onDoor,masks*mix(.81,1.,bonnet));
  return mix(paint,ink*1.27,printCoverage*ink_settings.x);
 }
 float y=dot(ink,vec3(.23,.66,.11));
 vec3 dye=mix(paint*(.14+1.38*y),vec3(.94,.97,1.),smoothstep(.42,.93,y)*.9);
 vec3 print_rgb=mix(dye,ink*1.52,ink_settings.y);
 float weight=ink_settings.x*max(onDoor,masks*(.61+.24*ink_settings.y+.15*smoothstep(.04,.45,y)));
 return mix(paint,print_rgb,clamp(weight,0.,1.));
}

// Surface-space projection clips to painted panels. Both doors use the same front-to-back orientation.
uniform sampler2D badge_map:source_color,filter_linear_mipmap,repeat_disable;
uniform vec4 badge_center=vec4(0.0); // xyz, area code + 1
uniform vec4 badge_layout=vec4(0.0); // cos, sin, signed inverse size, inverse size
uniform vec4 badge_tile=vec4(0.0); // atlas column, row, strength, lower limit
uniform vec3 badge_tint:source_color=vec3(1.0);
uniform vec2 badge_grid=vec2(4.,3.);
// Ink lives below the existing coat. One lookup, irrespective of the panel.
// The print at the back is the helmet, the bonnet and roof share the mascot.
vec3 paddock_wrap(vec3 basecoat,vec3 p){
 float belt=panels.y;
 float side=abs(p.x)/panels.x;
 float h=max(.58,belt-.12);
 float wheelbase=panels.z;
 float z=p.z+wheelbase+ink_settings.z;
 bool rear=p.z>wheelbase+.44*ink_settings.w;
 bool hood=z<panels.w+.02;
 vec2 tile=vec2(2.,1.);
 vec2 uv;
 if(side>.69 && p.y<belt+.085){
  // Compress the outside of the print across the wheel arches. Keep the
  // central portrait close to 1:1 between the handles and sill.
  float d=-p.z/(1.15*h);
  uv=vec2(.5+.495*d*inversesqrt(.37+d*d),.45-(p.y-belt*.51-.06)/h);
 }else if(rear){
  tile.x=1.;
  uv=vec2(.5+p.x/(2.*panels.x),.5-(p.y-.51*belt)/h);
 }else{
  tile.x=0.;
  float v=hood?z/max(.48,panels.w):(p.z+.15)/max(1.,wheelbase*1.4)+.5;
  uv=vec2(.5-p.x/(1.84*panels.x),1.-v);
 }
 vec3 ink=texture(badge_map,(tile+clamp(uv,vec2(.023),vec2(.977)))/vec2(3.,2.)).rgb;
 return mix(basecoat,ink*1.23,badge_tile.z*.97);
}
vec3 marked_paint(vec3 basecoat,vec3 p){
 if(badge_center.w<.5)return basecoat;
 if(badge_center.w>4.5)return paddock_wrap(basecoat,p);
 vec3 d=p-badge_center.xyz;
 bool door=badge_center.w==2.;
 float surface=door?smoothstep(.0,.13,abs(p.x)-badge_center.x+.18):smoothstep(-.24,-.068,d.y);
 if(door)surface*=smoothstep(.07,.16,p.y)*(1.-smoothstep(badge_tile.w-.02,badge_tile.w+.08,p.y));
 vec2 q=door?vec2(-d.z,-d.y):vec2(d.x,d.z);
 q=vec2(dot(q,badge_layout.xy),dot(q,vec2(-badge_layout.y,badge_layout.x)))*badge_layout.zw;
 float alpha=1.-smoothstep(.406,.49,max(abs(q.x),abs(q.y)));
 vec4 ink=texture(badge_map,(clamp(q,vec2(-.485),vec2(.485))+.5+badge_tile.xy)/badge_grid);
 return mix(basecoat,ink.rgb*badge_tint,ink.a*alpha*badge_tile.z*surface);
}
