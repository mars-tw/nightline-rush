extends RefCounted
const LOCATORS=["Plate","Script","Door","Number","Canopy","Bonnet","Trunk","LampL","LampR","JetL","JetR"]
const HUBS=["FrontL","FrontR","RearL","RearR"]
const PAINT=preload("res://motors/lacquer.gdshader")
const FONT=preload("res://art/Speed.ttf")

# 燈片、燈條離車殼的高度不同，各自往下貼。位置表由 tools/ui/lamps.py 量出來。
const SINK={"lens":.009,"reflector":.013,"optic":.021,"day":.025,"drl":.028}
# 這幾台前保桿已經有一組頭燈，引擎蓋上多出來的那組收進車殼裡。
const SINGLE=["c01"]
static var lamp_spots={}
static var compat_shader:Shader
static var finish_map:ImageTexture
static var footprints:PackedByteArray
static var track_hardware:PackedScene
static func response():
	if !finish_map:
		footprints=FileAccess.get_file_as_bytes("res://data/response.bin")
		assert(footprints.size()==65536)
		finish_map=ImageTexture.create_from_image(Image.create_from_data(128,128,false,Image.FORMAT_RGBA8,footprints))
	return finish_map

static func spots():
	if lamp_spots.is_empty():lamp_spots=JSON.parse_string(FileAccess.get_file_as_string("res://data/lamps.json"))
	return lamp_spots

static func contact_size(load_fraction:float)->float:
	if footprints.is_empty():response()
	var k=clampi(roundi(127.*load_fraction),0,127)
	return footprints[4*k+3]*.001
const ALLOY={
	"black":["03050a",.05,.1],"tire":["101115",.09,.05],"disc":["424b55",.46,.77],
	"carbon":["171b26",.46,.68],"trim":["0e121b",.24,.14],"glass":["091525",.83,.4],
	"brushed":["77828c",.63,.88],"mirror":["ccd7e4",.97,.90],"line":["dedddb",.61,.21],
	"brake":["721022",.48,.31],"led":["ff0b1d",.53,.17,.72],"day":["9ad3fd",.64,.2,1.22],
	"drl":["9dcfff",.52,.29,.72],"cherry":["85091c",.65,.26],"optic":["243958",.9,.45],
	"reflector":["9caabd",.9,.93],"lens":["0b1724",.71,.31],
	"caliper":["da2011",.5,.45],"milled":["bbc6d4",.82,.94],"barrel":["262934",.36,.68],
	"emboss":["595d63",.20,.08],"bead":["22252b",.18,.12],"groove":["05070a",.1,.08],
	"signal":["ff7e09",.19,.15,.94],"tow":["fe190d",.44,.3]
}
const PART={"tire":1,"bead":1,"disc":2,"rim":3,"milled":4,"barrel":5,"caliper":6,"groove":7,"optic":8,"lens":9,"reflector":10,"cherry":11,"led":12,"day":13,"drl":14,"emboss":15,"rolling":16}

static func wheel_style(c):
	if c.get("primer",false):return 0
	var option=int(c.get("fit",[0,0])[1])
	var stock=stock_wheel(c)
	# Reserve the 12-spoke die for cars already wearing one of the new castings.
	if option!=0:return 7 if option==stock else option
	return stock

static func stock_wheel(c):
	match str(c.shell.shape):
		"prototype","crown","bridge","mid","longnose":return 4
		"hatch","brake","estate","kamm","box":return 5
		"arc","barchetta","wedge","targa":return 6
		"saloon","muscle","fast":return 7
		_:return 0

static func roll(hub,steering,angle):
	# The tyre and rotor spin. The opposed pistons stay upright, turning only with the knuckle.
	hub.basis=Basis(Vector3.UP,steering)*Basis(Vector3.RIGHT,angle)
	hub.get_node("Upright").basis=Basis(Vector3.RIGHT,-angle)

static func film_on(out,c):
	if c.get("primer",false)||c.get("clay",false)||c.get("film",0)==5:return
	var slot=int(c.get("film",0))
	var custom=slot==0
	var panel=int(c.livery.panel) if custom else 4
	var row=int(c.livery.row) if custom else slot-1
	if custom&&panel>=5:
		var focus=c.livery.focus
		out.set_shader_parameter("registration",Vector2(focus[0],focus[1]))
	var body=c.shell
	out.set_shader_parameter("artwork",load("res://art/lacquer/panel%d.png"%panel))
	out.set_shader_parameter("panels",Vector4(body.width*.005,body.belt*.01,body.base*.01,row))
	var strength=1. if custom else .9
	out.set_shader_parameter("ink_settings",Vector4(strength,1. if custom else 0.,body.fore*.01,body.hood*.01))

static func coat(key:String,c:Dictionary,studio:bool):
	if key=="kit30":
		var hardware=ShaderMaterial.new()
		hardware.shader=preload("res://motors/kit30.gdshader")
		hardware.set_shader_parameter("studio",load("res://art/garage.png" if studio else "res://art/harbor.png"))
		hardware.set_shader_parameter("body",Color(c.spray if int(c.fit[0]) else c.color))
		hardware.set_shader_parameter("pin",Color(c.contrast if int(c.fit[0]) else c.get("accent","e5b566")))
		return hardware
	if key=="trim29":
		var trim=ShaderMaterial.new()
		trim.shader=load("res://motors/trim29.gdshader")
		if !studio:trim.set_shader_parameter("beads36",load("res://art/terrain/beads36.png"))
		trim.set_shader_parameter("sheet",load("res://motors/tail24/c04_map.png"))
		trim.set_shader_parameter("studio",load("res://art/garage.png" if studio else "res://art/harbor.png"))
		var anodized="b7d9fa"
		match c.shell.shape:
			"prototype","crown","bridge":anodized="ebba67"
			"brake","hatch","estate","kamm":anodized="70bdff"
			"longnose","muscle","box":anodized="ebcdb1"
			"mid","targa","arc":anodized="a9aafa"
		trim.set_shader_parameter("alloy",Color(anodized))
		# Plate and jet vary per wheelbase. Keep the vent hardware off the
		# number panel, even on the two short-nose prototypes.
		var style=0
		match c.shell.shape:
			"box","muscle","saloon","longnose":style=1
			"wedge","arc","prototype","crown","bridge","mid":style=2
			"targa","barchetta","coupe","fast":style=3
		trim.set_shader_parameter("frame_style",style)
		trim.set_shader_parameter("finish_tint",Color(c.spray if c.fit[0] else c.get("accent",c.color)))
		return trim
	var batch=key=="rolling"
	var model=int(c.model)
	var boss=c.id=="zero"
	var gt=int(c.tier)>=4||c.source=="rival"
	var vals=ALLOY.get(key,["344155",.64,.7])
	if key=="rolling":key="rim"
	var tail=key=="tail24"
	if tail:key="paint"
	if key=="paint":
		vals=["171922" if boss else ("ff411a" if c.id=="c01" else c.color),.92,.36]
	elif key=="accent":
		vals=["efb447" if boss else (["f1efe3","94f5ef","fa2944","ffbf34","f6fa63","161d27"][model%6] if gt else "202331"),.65,.75]
	elif key=="rim":vals=["c99448" if boss else ["b78f5b","919eac","595e69","a88154"][model%4],.74,.87]
	elif key=="caliper":vals=["ef991b" if boss||c.shell.shape in ["prototype","crown","bridge"] else ("2472c5" if c.shell.shape in ["estate","saloon"] else "e32513"),.57,.4]
	if c.source=="tour":
		if key=="accent":vals=[{"r01":"15304d","r02":"3672ce","r03":"ffe975"}[c.id],.73,.62]
		if key=="rim":vals=[{"r01":"c8eaff","r02":"e3aa42","r03":"363c56"}[c.id],.89,.81]
	if c.source=="legend"&&key=="accent":vals=[c.accent,.76,.63]
	var mods=c.get("fit",[0,0,0,0,0])
	if mods[0]>0:
		if key=="paint":vals=[c.spray,.94,.42]
		if key=="accent":vals=[c.contrast,.76,.66]
	if key=="rim"&&mods[1]>0:vals=[["","d29647","e4ecff","384359","be7942","608ece","eff6ff"][mods[1]],.85,.88]
	if c.get("primer",false):
		if key=="paint":vals=["adb6c2",.78,.52]
		if key=="accent"||key=="rim":vals=["5d6877",.68,.58]
		if key in ["signal","tow","line"]:vals=["505961",.47,.24]
	if c.get("clay",false):vals=["c5c8ca",.18,.02]
	var out=ShaderMaterial.new()
	if RenderingServer.get_current_rendering_method()=="gl_compatibility":
		if !compat_shader:
			compat_shader=Shader.new()
			compat_shader.code="""shader_type spatial;
			render_mode unshaded,cull_disabled;
			#include "res://motors/film.gdshaderinc"
			#include "res://motors/rain36.gdshaderinc"
			uniform float travel=0.;
			uniform float street=0.;
			uniform vec4 light_bank=vec4(0.);
			uniform float covered=0.;
			varying vec3 fitpos;
			uniform int wire_count=0;
			uniform vec3 wires[12];
			void vertex(){
				for(int i=0;i<wire_count;i++){
					if(abs(VERTEX.z-wires[i].x)<.007&&VERTEX.y>wires[i].y&&VERTEX.y<wires[i].z){VERTEX=vec3(0.,.5,0.);break;}
				}
				fitpos=VERTEX;
			}
			uniform vec3 pigment : source_color;
			uniform float lamp;
			uniform bool is_tail=false;
			uniform sampler2D tail_map:source_color,filter_linear_mipmap,repeat_disable;
			uniform sampler2D tail_nrm:filter_linear_mipmap,repeat_disable;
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
				vec3 ink=marked_paint(wrap_ink(pigment,fitpos),fitpos);
				vec3 reflection=(env*.55+vec3(.13,.21,.32)*rim*rim)*gloss*gloss;
				vec3 paint_col=ink*(light+.09+lamp)+reflection;
				if(badge_center.w>4.5){
					// The satin print diffuses the broad reflection. Keep a narrow
					// gloss on panel edges, so the face stays legible in the garage.
					paint_col=ink*(vec3(.59)+light*.41)+reflection*(.12+.38*rim*rim);
				}
				paint_col=clear_film36(paint_col,fitpos,r,n,env,1.-rim,gloss,light_bank.w,street,travel,covered,length(VERTEX));
				if(is_tail){
					vec4 td=texture(tail_map,UV);
					vec4 tr=texture(tail_nrm,UV);
					vec3 det=td.rgb*(light+.22)+env*.18*tr.a;
					det=mix(det,td.rgb*vec3(1.2,.35,.35)*1.45+vec3(.25,.05,.02),tr.b);
					ALBEDO=mix(det,paint_col*clamp(td.r*1.4,.2,1.),smoothstep(.35,.65,td.a));
				}else ALBEDO=paint_col;
			}"""
		out.shader=compat_shader
		if !studio&&key in ["paint","glass"]:out.set_shader_parameter("beads36",load("res://art/terrain/beads36.png"))
		if key=="paint":film_on(out,c)
		if tail:
			out.set_shader_parameter("is_tail",true)
			out.set_shader_parameter("tail_map",load("res://motors/tail24/"+c.id+"_map.png"))
			out.set_shader_parameter("tail_nrm",load("res://motors/tail24/"+c.id+"_nrm.png"))
		out.set_shader_parameter("studio",load("res://art/garage.png" if studio else "res://art/harbor.png"))
		out.set_shader_parameter("gloss",vals[1])
		out.set_shader_parameter("pigment",Color("d9180c") if !studio&&c.id=="c01"&&key=="paint"&&int(c.get("fit",[0])[0])==0 else Color(vals[0]))
		out.set_shader_parameter("lamp",vals[3] if vals.size()>3 else 0.)
		return out
	out.shader=PAINT
	if !studio&&key in ["paint","glass"]:out.set_shader_parameter("beads36",load("res://art/terrain/beads36.png"))
	out.set_shader_parameter("part",16 if batch else int(PART.get(key,0)))
	if batch||key in ["caliper","milled","rim","lens","reflector","day","optic","carbon","led","drl","black"]||tail:
		var accent=Color(c.spray if int(mods[0]) else c.get("accent",c.color))
		out.set_shader_parameter("signature",accent)
		if key=="black":out.set_shader_parameter("part",18)
	out.set_shader_parameter("clay",bool(c.get("clay",false)))
	if key=="paint":out.set_shader_parameter("brdf",response())
	if tail:
		out.set_shader_parameter("part",17)
		out.set_shader_parameter("tail_map",load("res://motors/tail24/"+c.id+"_map.png"))
		out.set_shader_parameter("tail_nrm",load("res://motors/tail24/"+c.id+"_nrm.png"))
	if batch:out.set_shader_parameter("caliper_color",Color("ef991b" if boss||c.shell.shape in ["prototype","crown","bridge"] else ("2472c5" if c.shell.shape in ["estate","saloon"] else "e32513")))
	if key=="paint":film_on(out,c)
	out.set_shader_parameter("enamel",1.0 if key=="paint" else 0.0)
	out.set_shader_parameter("pigment",Color("d9180c") if !studio&&c.id=="c01"&&key=="paint"&&int(c.get("fit",[0])[0])==0 else Color(vals[0]))
	out.set_shader_parameter("studio",load("res://art/garage.png" if studio else "res://art/harbor.png"))
	out.set_shader_parameter("gloss",vals[1])
	out.set_shader_parameter("metal",vals[2])
	out.set_shader_parameter("lamp",.72 if tail else (vals[3] if vals.size()>3 else 0.0))
	out.set_shader_parameter("weave",1.0 if key=="carbon" else 0.0)
	out.set_shader_parameter("glazing",1.0 if key=="glass" else 0.0)
	out.set_shader_parameter("race",0.0 if studio else 1.0)
	return out

static func mark(root,caption,xyz,angles,sz,col):
	var n=Label3D.new()
	n.font=FONT
	n.text=caption
	n.font_size=86
	n.outline_size=5 if sz>.002 else 1
	n.outline_modulate=Color("050917")
	n.pixel_size=sz
	n.modulate=col
	n.position=xyz
	n.rotation=angles
	n.double_sided=false
	n.no_depth_test=false
	n.render_priority=4
	root.add_child(n)

# The showroom needs a separate movable mount per slot. On the road, merge
# all four parts (incl. wheel arches and paired tips) into a single draw call.
static func mount_batch(batches,slot,studio):
	var group=slot if studio else -1
	if !batches.has(group):
		var batch=SurfaceTool.new()
		batch.begin(Mesh.PRIMITIVE_TRIANGLES)
		batches[group]=batch
	return batches[group]

static func fit_hardware(root,parts,c,kit,labels,studio):
	var wing=int(kit[2])
	var aero=int(kit[3])
	var exhaust=int(kit[5]) if kit.size()>5 else 0
	var hood=int(kit[6]) if kit.size()>6 else 0
	if wing<=3&&aero<=2&&exhaust==0&&hood==0:return
	if !track_hardware:track_hardware=load("res://motors/platform/kit30.glb")
	var models=track_hardware.instantiate()
	var batches={}
	if wing>3:
		var batch=mount_batch(batches,2,studio)
		var mount=parts.get_node("Wing3")
		var extent=mount.get_aabb().size
		var fit=Basis.from_scale(Vector3(extent.x/1.98,extent.y/.684,1.))
		batch.append_from(models.get_node("Blade"+str(wing)).mesh,0,Transform3D(fit,mount.position))
	if aero>2:
		var batch=mount_batch(batches,3,studio)
		var mount=parts.get_node("Aero2")
		var extent=mount.get_aabb().size
		var fit=Basis.from_scale(Vector3(extent.x/2.038,1.,extent.z/4.795))
		var at=Vector3(0.,0.,mount.position.z)
		batch.append_from(models.get_node("Floor"+str(aero)).mesh,0,Transform3D(fit,at))
		if aero in [3,6]:
			for axle in ["FrontR","RearR"]:
				var hub=root.get_node(axle).position
				var width=(absf(hub.x)+.155)/.93
				var flare=Basis.from_scale(Vector3(width,1.,1.))
				batch.append_from(models.get_node("Flare"+str(aero)).mesh,0,Transform3D(flare,Vector3(0.,0.,hub.z)))
	if exhaust:
		var batch=mount_batch(batches,5,studio)
		for end in ["JetL","JetR"]:
			var lip=labels[end]
			batch.append_from(models.get_node("Tail"+str(exhaust)).mesh,0,Transform3D(Basis.IDENTITY,lip))
			labels[end]=lip+Vector3.BACK*.104
	if hood:
		var batch=mount_batch(batches,6,studio)
		var mark=models.get_node("Mount_"+c.id)
		var fit=Basis(Vector3.RIGHT,Vector3.UP,Vector3(0.,mark.position.y,mark.scale.z))
		var at=Vector3(0.,mark.position.x,mark.position.z)
		batch.append_from(models.get_node("Bonnet"+str(hood)).mesh,0,Transform3D(fit,at))
	for slot in batches:
		var panel=MeshInstance3D.new()
		panel.name="TrackHardware" if slot<0 else "Mount35_"+str(slot)
		if slot>=0:panel.set_meta("mount_slot",slot)
		panel.mesh=batches[slot].commit()
		panel.mesh.surface_set_material(0,models.get_node("Blade4").mesh.surface_get_material(0))
		root.add_child(panel)
	models.free()

static func assemble(c:Dictionary,high:bool,studio:bool,tires:Array):
	var special=c.id in ["zero","legend15"]
	var gt=int(c.tier)>=4||c.source=="rival"
	var neutral=c.get("primer",false)
	var reduced=!studio
	var tier="Race" if reduced else "Showroom"
	var root=load("res://motors/platform/"+tier+"/"+c.id+".glb").instantiate()
	root.set_meta("shell",c.id)
	root.set_meta("road_mesh",reduced)
	root.set_meta("platform",tier)
	if studio:
		# Reuse the visible mesh. Never retain both levels just to draw a reflection.
		root.set_meta("reflection_mesh",root.get_node("Coachwork").mesh)
	var labels={}
	for id in LOCATORS:
		var point=root.get_node(id)
		labels[id]=point.position
		point.free()
	labels.DoorL=Vector3(-labels.Door.x,labels.Door.y,labels.Door.z)
	root.set_meta("mounts",labels)
	var kit=c.get("fit",[0,0,0,0,0])
	if neutral:kit=[0,0,0,0,0]
	root.set_meta("fit",kit)
	if !neutral:
		# 每款只讀自己的一個配件網格，車尾已整合進車殼的十二款沿用原先版本。
		var trim_path="res://motors/tail24/trim29/"+c.id+".glb"
		if !c.get("clay",false)&&ResourceLoader.exists(trim_path):
			root.add_child(load(trim_path).instantiate())
		var parts=load("res://motors/platform/Parts/"+c.id+".glb").instantiate()
		fit_hardware(root,parts,c,kit,labels,studio)
		for prefix in ["Wing","Aero","Stripe"]:
			var group={"Wing":2,"Aero":3,"Stripe":4}[prefix]
			var slot=int(kit[group])
			if slot==0&&prefix!="Wing":continue
			if (prefix=="Wing"&&slot>3)||(prefix=="Aero"&&slot>2):continue
			var part=parts.get_node(prefix+str(slot))
			if studio:part.set_meta("mount_slot",group)
			part.owner=null
			parts.remove_child(part)
			root.add_child(part)
		parts.free()
	var hardware=load("res://motors/platform/"+tier+"/hardware.glb").instantiate()
	var style=wheel_style(c)
	root.set_meta("wheel_style",style)
	var spoke=hardware.get_node("Rim"+str(style))
	spoke.owner=null
	hardware.remove_child(spoke)
	for nm in HUBS:
		var socket=root.get_node(nm)
		var origin=socket.position
		socket.free()
		var hub=hardware.get_node(nm)
		hub.owner=null
		hardware.remove_child(hub)
		hub.position=origin
		root.add_child(hub)
		tires.append(hub)
		var disk=spoke.duplicate(0) if nm!="RearR" else spoke
		disk.rotation.y=PI if nm.ends_with("L") else 0.
		hub.add_child(disk)
		if studio:disk.set_meta("mount_slot",1)
		# Keep the player's actual casting spinning under its exposure blur.
		# Only remote wheels switch to the cheaper baked spokes at speed.
		if reduced&&!high:disk.set_meta("spokes",true)
		var knuckle=Node3D.new()
		knuckle.name="Upright"
		hub.add_child(knuckle)
		var caliper=hardware.get_node("Caliper").duplicate(0)
		caliper.scale=Vector3(-1. if nm.ends_with("L") else 1.,1.,1. if nm.begins_with("Front") else -1.)
		if nm.begins_with("Rear"):caliper.scale*=Vector3(1.,.91,.91)
		knuckle.add_child(caliper)
		if reduced&&!neutral:
			var whirl=MeshInstance3D.new()
			whirl.name="Whirl"
			whirl.mesh=QuadMesh.new();whirl.mesh.size=Vector2(.6,.6)
			var spin=ShaderMaterial.new()
			spin.shader=load("res://rim24.gdshader")
			spin.set_shader_parameter("sheet",load("res://street24/rims.png"))
			spin.set_shader_parameter("cell",Vector2(style%4,style/4))
			spin.set_shader_parameter("show_casting",high)
			spin.set_shader_parameter("pigment",Color(ALLOY.get("rim",["8d95a3"])[0]))
			whirl.material_override=spin
			whirl.position.x=-.151 if nm.ends_with("L") else .151
			whirl.rotation.y=-PI*.5 if nm.ends_with("L") else PI*.5
			whirl.visible=false
			knuckle.add_child(whirl)
	hardware.free()
	var dict={}
	for node in root.find_children("*","MeshInstance3D",true,false):
		if node.name=="Whirl":continue   # 輪框轉動的圓盤自己帶材質
		if studio:node.lod_bias=3.
		for i in node.mesh.get_surface_count():
			var key=node.mesh.surface_get_material(i).resource_name
			if !dict.has(key):dict[key]=coat(key,c,studio)
			node.set_surface_override_material(i,dict[key])
	if studio:
		var spot=spots().lamps.get(c.id,[])
		if spot.size()==9:
			for key in SINK:
				if !dict.has(key):continue
				dict[key].set_shader_parameter("sink",.3 if c.id in SINGLE else SINK[key])
				dict[key].set_shader_parameter("lamp_low",Vector3(spot[0],spot[1],spot[2]))
				dict[key].set_shader_parameter("lamp_high",Vector3(spot[3],spot[4],spot[5]))
				dict[key].set_shader_parameter("lamp_slope",Vector3(spot[6],spot[7],spot[8]))
	elif dict.has("trim"):
		var rows=spots().wires.get(c.id,[])
		var list=PackedVector3Array()
		for row in rows:list.append(Vector3(row[0],row[1],row[2]))
		if list.size():
			dict.trim.set_shader_parameter("wires",list)
			dict.trim.set_shader_parameter("wire_count",mini(12,list.size()))
	for whirl in root.find_children("Whirl","",true,false):
		var finish=dict.get("rim",dict.get("rolling",dict.get("milled")))
		if finish:whirl.material_override.set_shader_parameter("pigment",finish.get_shader_parameter("pigment"))
	root.set_meta("coats",dict.values())
	root.set_meta("moving_paint",dict.get("paint"))
	if !studio&&dict.has("glass"):root.set_meta("window36",dict.glass)
	root.set_meta("tire_finish",dict.get("rolling"))
	if dict.has("tail24"):root.set_meta("tail_coat",dict.tail24)
	elif dict.has("trim29"):root.set_meta("tail_coat",dict.trim29)
	root.set_meta("stop_lamp",dict.get("tail24",dict.get("led")))
	if neutral||c.get("clay",false):return root
	if studio&&root.has_node("Coachwork")&&ResourceLoader.exists("res://motors/cabin35.glb"):
		preload("res://motors/cabin35.gd").install(root,c)
	if dict.has("trim29"):
		dict.trim29.set_shader_parameter("number_plate",labels.Plate)
		dict.trim29.set_shader_parameter("tailpipe",labels.JetR)
	var code="000" if special else str(int(c.get("number",int(c.model)+1))).pad_zeros(2)
	if c.source=="tour":code={"r01":"31","r02":"42","r03":"07"}[c.id]
	if high||gt||c.has("number"):
		var series={"legend":"GT","weekly":"WK","black21":"BP","tour":"TR","rival":"RS","story":"SC","season":"SE","signature":"SP","apex":"AP","rookie":"RK"}.get(c.source,"NR")
		mark(root,(series+"   "+code if c.id!="zero" else "0 0 0"),labels.Plate,Vector3.ZERO,.00127 if code.length()>2 else .00139,Color("f1c16b") if special else Color("e5f1ff"))
		if c.shell.feature!="rack"&&c.shell.tail not in ["crown","orbit"]:
			var title=c.get("mark","EMPEROR" if special else c.name.split(" ")[0].to_upper())
			if !title.is_valid_identifier():title="NIGHTLINE"
			mark(root,title,labels.Script,Vector3.ZERO,.00064,Color(c.get("accent","cbd9e7")))
		if gt||c.has("number"):
			for side in [-1,1]:
				var p=labels.Number
				p.x*=side
				mark(root,code,p,Vector3(0,side*PI/2,0),.00236,Color("ffcf6e") if special else Color.WHITE)
	return root
