shader_type canvas_item;
render_mode unshaded;
uniform float speed;
uniform float boost;
uniform float bend;
uniform float damage;
void fragment(){
 vec2 p=UV-vec2(.5+.12*bend,.427);
 float edge=smoothstep(.222,.618,length(p*vec2(1.,.76)));
 float blur=(speed*.075+boost*.112+abs(bend)*.056)*edge*edge;
 vec2 ray=(p+vec2(bend*.52,0.))*blur;
 vec3 rgb=texture(TEXTURE,UV).rgb;
 // Apply a small contrast-aware resolve around the car. Keep HUD text outside this pass.
 if(edge<.32&&UV.y>.34){
  vec2 dx=vec2(TEXTURE_PIXEL_SIZE.x,.0);
  vec2 dy=vec2(.0,TEXTURE_PIXEL_SIZE.y);
  vec3 a=texture(TEXTURE,UV+.76*dx).rgb;
  vec3 b=texture(TEXTURE,UV-.76*dx).rgb;
  vec3 c=texture(TEXTURE,UV+.76*dy).rgb;
  vec3 d=texture(TEXTURE,UV-.76*dy).rgb;
  vec3 contrast=abs(a-b)+abs(c-d);
  rgb=mix(rgb,(a+b+c+d)*.25,.44*smoothstep(.07,.38,dot(contrast,vec3(.27,.61,.12))));
 }
 if(blur>.00035){
  for(int i=1;i<8;i++) rgb+=texture(TEXTURE,UV-ray*float(i)/7.).rgb;
  rgb*=.125;
 }
 float vignette=smoothstep(.27,.72,length(UV-.5));
 rgb=(rgb-.34)*1.058+.34;
 rgb*=1.-vignette*.42;
 rgb+=vec3(.013,.021,.044)*vignette;
 rgb+=vignette*vignette*(boost*vec3(.01,.12,.21)+damage*vec3(.77,.072,.01));
 COLOR=vec4(rgb,1.);
}
