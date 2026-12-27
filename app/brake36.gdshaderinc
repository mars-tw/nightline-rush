// 路面座標隨彎道起伏，車身後緣向後照。濕地有窄亮芯，乾地以短的漫反射為主。
vec3 brake_spill36(vec2 relative, float pressure, float water, float grit36, float grooves, float marking){
 float aft=-relative.y-1.94;
 if(aft<-.28 || aft>7.0 || abs(relative.x)>3.25) return vec3(0.);
 float z=max(aft,0.);
 float lateral=abs(abs(relative.x)-(.66+.04*z+.13*(grooves-.5)));
 float occlusion=smoothstep(-.28,.20,aft)*(1.-smoothstep(5.25,7.,z));
 float scatter=exp(-lateral/(.34+.16*z)-z*(1.55-.55*water));
 float specular=exp(-lateral/(.12+.033*z)-.53*z)*water;
 float roughness=.42+grit36*.91+grooves*.28;
 float energy=scatter*(.05+.89*pressure)+specular*(.23+1.41*pressure);
 return vec3(1.,.022,.009)*energy*occlusion*roughness*(1.+.24*marking);
}
