extends RefCounted
const LOW={"gt":"gt_run","street":"street_run"}
const PAINT=preload("res://motors/lacquer.gdshader")
const FONT=preload("res://art/Speed.ttf")

static var compat_shader:Shader
const ALLOY={
	"black":["03050a",.05,.1],"tire":["101115",.09,.05],"disc":["424b55",.46,.77],
	"carbon":["171b26",.46,.68],"trim":["0e121b",.24,.14],"glass":["091525",.83,.4],
	"brushed":["77828c",.63,.88],"mirror":["ccd7e4",.97,.90],"line":["dedddb",.61,.21],
	"brake":["921314",.36,.48],"led":["ff1426",.28,.12,2.2],"day":["d4f8ff",.38,.3,1.8],
	"signal":["ff7e09",.19,.15,.94],"tow":["fe190d",.44,.3]
}
static func coat(key:String,c:Dictionary,studio:bool):
	var model=int(c.model)
	var boss=c.id=="zero"
	var gt=int(c.tier)>=4||c.source=="rival"
	var vals=ALLOY.get(key,["344155",.64,.7])
	if key=="paint":
		vals=["171922" if boss else ("ff411a" if c.id=="c01" else c.color),.92,.36]
	elif key=="accent":
		vals=["efb447" if boss else (["f1efe3","94f5ef","fa2944","ffbf34","f6fa63","161d27"][model%6] if gt else "202331"),.65,.75]
	elif key=="rim":vals=["d39848" if boss else ["9c734b","c3cfdd","555d68","ad8465"][model%4],.71,.84]
	if c.source=="tour":
		if key=="accent":vals=[{"r01":"15304d","r02":"3672ce","r03":"ffe975"}[c.id],.73,.62]
		if key=="rim":vals=[{"r01":"c8eaff","r02":"e3aa42","r03":"363c56"}[c.id],.89,.81]
	var out=ShaderMaterial.new()
	if RenderingServer.get_current_rendering_method()=="gl_compatibility":
		if !compat_shader:
			compat_shader=Shader.new()
			compat_shader.code="""shader_type spatial;
			render_mode unshaded,cull_disabled;
			uniform vec3 pigment : source_color;
			uniform float lamp;
			uniform vec3 horizon=vec3(.55,.5,3.8);
			uniform sampler2D studio:source_color,filter_linear_mipmap;
			uniform float gloss;
			void fragment(){
				vec3 n=normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz);
				vec3 v=normalize((INV_VIEW_MATRIX*vec4(VIEW,0.)).xyz);
				float rim=1.-abs(dot(n,v));
				vec3 r=reflect(-v,n);
				float u=horizon.y+atan(r.x,-r.z)/horizon.z;
				vec3 env=texture(studio,vec2(1.-abs(mod(u,2.)-1.),clamp(horizon.x-.58*r.y,.01,.98))).rgb;
				vec3 light=vec3(.36,.41,.51)*(.43+max(0.,n.y));
				ALBEDO=pigment*(light+.09+lamp)+(env*.55+vec3(.13,.21,.32)*rim*rim)*gloss*gloss;
			}"""
		out.shader=compat_shader
		out.set_shader_parameter("studio",load("res://art/garage.png" if studio else "res://art/harbor.png"))
		out.set_shader_parameter("gloss",vals[1])
		out.set_shader_parameter("pigment",Color(vals[0]))
		out.set_shader_parameter("lamp",vals[3] if vals.size()>3 else 0.)
		return out
	out.shader=PAINT
	out.set_shader_parameter("enamel",1.0 if key=="paint" else 0.0)
	out.set_shader_parameter("pigment",Color(vals[0]))
	out.set_shader_parameter("studio",load("res://art/garage.png" if studio else "res://art/harbor.png"))
	out.set_shader_parameter("gloss",vals[1])
	out.set_shader_parameter("metal",vals[2])
	out.set_shader_parameter("lamp",vals[3] if vals.size()>3 else 0.0)
	out.set_shader_parameter("weave",1.0 if key=="carbon" else 0.0)
	out.set_shader_parameter("glazing",1.0 if key=="glass" else 0.0)
	out.set_shader_parameter("race",0.0 if studio else 1.0)
	return out

static func mark(root,caption,xyz,angles,sz,col):
	var n=Label3D.new()
	n.font=FONT
	n.text=caption
	n.font_size=86
	n.outline_size=0
	n.pixel_size=sz
	n.modulate=col
	n.position=xyz
	n.rotation=angles
	n.double_sided=false
	n.no_depth_test=false
	n.render_priority=4
	root.add_child(n)

static func assemble(c:Dictionary,high:bool,studio:bool,tires:Array):
	var special=c.id=="zero"
	var gt=int(c.tier)>=4||c.source=="rival"
	var model="apex" if special else ("gt" if gt else "street")
	if c.source=="tour":model=c.id
	if !special&&!studio&&(!high||RenderingServer.get_current_rendering_method()=="gl_compatibility"):model=LOW.get(model,model+"_run")
	var src=load("res://motors/"+model+".glb")
	var root=src.instantiate()
	root.set_meta("base_scene",src)
	var dict={}
	for node in root.find_children("*","MeshInstance3D",true,false):
		for i in node.mesh.get_surface_count():
			var key=node.mesh.surface_get_material(i).resource_name
			if !dict.has(key):dict[key]=coat(key,c,studio)
			node.set_surface_override_material(i,dict[key])
	root.set_meta("coats",dict.values())
	for nm in ["FrontL","FrontR","RearL","RearR"]:
		tires.append(root.find_child(nm,true,false))
	var m=int(c.model)
	var code="000" if special else str(m+1).pad_zeros(2)
	if c.source=="tour":code={"r01":"31","r02":"42","r03":"07"}[c.id]
	if high||gt:
		mark(root,"0 0 0" if special else ("TW    "+code if c.source=="tour" else "N R   "+code),Vector3(0,.425,2.396 if gt else 2.346),Vector3.ZERO,.00156,Color("f1c16b") if special else Color("e5f1ff"))
		mark(root,"E M P E R O R" if special else ("N I G H T L I N E" if gt else "K E S T R E L" if c.id=="c01" else "N I G H T L I N E"),Vector3(0, .502 if gt else .612,2.402 if gt else 2.326),Vector3.ZERO,.00065,Color("d7e2ef"))
		if gt:
			for side in [-1,1]:
				mark(root,code,Vector3(side*.967,.546,-.247),Vector3(0,side*PI/2,0),.00465,Color("ffcf6e") if special else Color.WHITE)
				mark(root,"BLACK   APEX" if special else "NR   WORKS",Vector3(side*.972,.339,-.24),Vector3(0,side*PI/2,0),.00111,Color.WHITE)
			mark(root,"BLACK   APEX" if special else "NIGHTLINE    GT",Vector3(0,1.251,2.039),Vector3(-PI/2-.14,0,0),.00236,Color("ffdf97") if special else Color.WHITE)
			for side in [-1,1]:
				mark(root,"P R O",Vector3(side*.994,.633,.27),Vector3(0,side*PI/2,0),.00106,Color("ffce69"))
				mark(root,"A V I A      /      A E R O",Vector3(side*.98,.265,.084),Vector3(0,side*PI/2,0),.00103,Color("eeefff"))
		else:
			for side in [-1,1]:
				mark(root,"N R    /    T U N E D",Vector3(side*.943,.256,-.508),Vector3(0,side*PI/2,0),.00122,Color("e9eef9"))
	root.scale=Vector3(1.0+((m%3)-1)*.012,1.0+((m%5)-2)*.009,1.+((m%4)-1.5)*.013)
	return root
