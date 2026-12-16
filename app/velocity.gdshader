shader_type canvas_item;
render_mode unshaded;
uniform float speed;
uniform float boost;
uniform float bend;
uniform float damage;
void fragment(){
 vec2 p=UV-vec2(.5+.12*bend,.427);
 float edge=smoothstep(.222,.618,length(p*vec2(1.,.76)));
 float blur=(speed*.051+boost*.093)*edge*edge;
 vec2 ray=p*blur;
 vec3 rgb=texture(TEXTURE,UV).rgb;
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
