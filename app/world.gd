extends Node3D
# Road distance grows toward -Z. Mesh strips give the road, windows and cars a shared frame.
var library: Dictionary
var camera: Camera3D
var vehicles: Array=[]
var tires: Array=[]
var cfg: Dictionary={}
const Road=preload("res://highway.gd")
const Chase=preload("res://slipstream.gd")
var course
var ride
var mesh_cache={}
var color_cache={}
var spin=0.0
var is_garage=true
var car_root: Node3D
var cam_base=Vector3(5.85,2.06,6.05)
var look_base=Vector3(-0.86,0.59,0.68)
var scene_t=0.0
var cam_offset=0.0
var hero: Node3D
var detail={}
var garage_angle=0.0
var accel_fx=[]
var builder=SurfaceTool.new()
const ART=preload("res://art/livery.png")
const GOLD=Color("ffc552")
const RED=Color("ff2541")
const DARK=Color("0a1021")

func _ready():
	camera=Camera3D.new()
	add_child(camera)
	camera.current=true
	camera.near=0.12
	camera.far=900
	var env=Environment.new()
	env.background_mode=Environment.BG_CLEAR_COLOR
	env.background_canvas_max_layer=-10
	camera.environment=env
	var sun=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-42,28,0)
	sun.light_energy=1.4
	add_child(sun)
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("ccd8ff")
	env.ambient_light_energy=0.85
	var edge=DirectionalLight3D.new()
	edge.rotation_degrees=Vector3(-10,-120,0)
	edge.light_color=Color("59aaff")
	edge.light_energy=2.2
	add_child(edge)

func clear():
	if car_root:
		remove_child(car_root)
		car_root.queue_free()
	car_root=Node3D.new()
	add_child(car_root)
	if course:course=null
	if ride:ride=null
	vehicles.clear()
	tires.clear()
	accel_fx.clear()
	hero=null

func mat(col:Color,glow=false):
	var key=col.to_html()+str(glow)
	if color_cache.has(key):return color_cache[key]
	var m=StandardMaterial3D.new()
	m.albedo_color=col
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	if glow:m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	if col.a<1:m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness=0.34
	m.metallic=0.18
	color_cache[key]=m
	return m

func box(root,pos,dims,col,glow=false):
	var n=MeshInstance3D.new()
	if !mesh_cache.has(dims):
		var b=BoxMesh.new()
		b.size=dims
		mesh_cache[dims]=b
	n.mesh=mesh_cache[dims]
	n.material_override=mat(col,glow)
	n.position=pos
	root.add_child(n)
	return n

func begin():
	builder=SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)

func quad(a,b,c,d,col:Color,fade=null):
	var second:Color=col if fade==null else fade
	builder.set_color(col)
	builder.add_vertex(a)
	builder.add_vertex(b)
	builder.set_color(second)
	builder.add_vertex(c)
	builder.add_vertex(c)
	builder.add_vertex(d)
	builder.set_color(col)
	builder.add_vertex(a)

func bake(parent):
	var vis=MeshInstance3D.new()
	var m=StandardMaterial3D.new()
	m.vertex_color_use_as_albedo=true
	m.vertex_color_is_srgb=true
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	vis.material_override=m
	vis.mesh=builder.commit()
	parent.add_child(vis)
	return vis

func shadow(root,r,length,offset,opacity):
	var n=MeshInstance3D.new()
	var b=PlaneMesh.new()
	b.size=Vector2(r,length)
	n.mesh=b
	n.position=Vector3(0,offset,0)
	var m=ShaderMaterial.new()
	var sh=Shader.new()
	sh.code="shader_type spatial; render_mode unshaded,cull_disabled,depth_draw_never; uniform float opacity=1.0; void fragment(){ vec2 v=abs(UV-vec2(0.5))*2.0; ALBEDO=vec3(0.002,0.003,0.01); ALPHA=opacity*(1.0-smoothstep(0.23,1.0,length(pow(v,vec2(2.0))))); }"
	m.shader=sh
	m.set_shader_parameter("opacity",opacity)
	n.material_override=m
	root.add_child(n)

const Coach=preload("res://motors/coach.gd")
func build_car(c:Dictionary,high=false,paint={}):
	var root=Coach.assemble(c,high,is_garage,tires)
	car_root.add_child(root)
	var gt=int(c.tier)>=4||c.source=="rival"
	var w=.943 if gt else .90
	var roof=1.287 if !gt else (1.135 if c.id=="zero" else 1.175)
	root.set_meta("gt",gt)
	if !is_garage&&course:
		for finish in root.get_meta("coats",[]):
			finish.set_shader_parameter("studio",course.vista.panorama)
			finish.set_shader_parameter("horizon",course.vista.params)
			finish.set_shader_parameter("air",course.vista.mist)
	if is_garage||!ride:
		shadow(root,3.38,6.15,.018,.89)
		if high:shadow(root,2.72,5.64,.03,.87)
	if !paint.is_empty():
		var v=library.decals.get(paint.decal,{})
		if v:
			var badge=Node3D.new()
			root.add_child(badge)
			var loc=int(paint.position)
			badge.position=[Vector3(paint.x*.3,.668 if gt else .73,-1.46),Vector3(w+.035,.51,paint.x*.5),Vector3(paint.x*.3,roof+.06,.21),Vector3(paint.x*.3,.84 if gt else .90,1.82)][loc]
			badge.rotation.z=-PI*.5 if loc==1 else 0.0
			badge.rotate_object_local(Vector3.UP,deg_to_rad(paint.angle))
			badge.scale=Vector3(-1 if paint.mirror else 1,1,1)*paint.scale
			var sticker=Sprite3D.new()
			sticker.texture=ART
			sticker.hframes=4
			sticker.vframes=3
			sticker.frame=int(v.theme)
			sticker.pixel_size=[.0022,.00125,.00185,.001][loc]
			sticker.rotation.x=-PI/2
			if loc==0:sticker.rotation.z=PI
			sticker.modulate=Color.WHITE.lerp(Color(v.color),.05*v.shape)
			sticker.modulate.a=paint.alpha
			sticker.position.y=.027
			badge.add_child(sticker)
			var col=Color(v.color);col.a=paint.alpha
			for i in 2+int(v.shape):
				var blade=box(badge,Vector3((i-1)*.082,.006,.24),Vector3(.052,.012,.26+.099*sin(i+v.theme)),col,true)
				blade.rotation.y=-.35
	if !is_garage&&ride:
		var shell=Node3D.new()
		shell.name="Suspension"
		for node in root.get_children():
			if node in tires:
				node.set_meta("rest",node.position)
				continue
			root.remove_child(node)
			shell.add_child(node)
		root.add_child(shell)
		root.set_meta("dimensions",root.scale)
	return root

func garage(c,paint={},zoom=false):
	clear()
	is_garage=true
	hero=build_car(c,true,paint)
	camera.fov=34.5 if !zoom else 40
	camera.position=cam_base
	camera.look_at(Vector3(-1.43,.757,1.415) if !zoom else Vector3(1.28,.39,-1.28))
	shadow(hero,4.55,7.6,.003,.33)
	garage_angle=.07
	hero.rotation.y=garage_angle

func path(d):
	return Vector3(cfg.a*sin(d/cfg.f+cfg.phase)+cfg.b*sin(d/cfg.g),1.7*sin(d/104.0+cfg.phase)+.63*sin(d/48.0),-d)
func dir(d):
	return (path(d+.25)-path(d)).normalized()
func road(d,x,y=0.0):
	return path(d)+dir(d).cross(Vector3.UP).normalized()*x+Vector3.UP*y
func ribbon(l,r,l2,r2,x1,x2,y1,y2,color,other=null):
	quad(l+r*x1+Vector3.UP*y1,l+r*x2+Vector3.UP*y2,l2+r2*x2+Vector3.UP*y2,l2+r2*x1+Vector3.UP*y1,color,other)

func build_track():
	var pal=[Color("59f9e4"),Color("ff5e8e"),Color("ffc655"),Color("fab89a"),Color("b4fc58"),Color("7dcfff"),Color("cc98ff"),Color("99ffc8"),GOLD][int(cfg.track)]
	var rng=RandomNumberGenerator.new()
	rng.seed=int(cfg.seed)
	var asphalt=Color("283348") if !cfg.wet else Color("152138")
	for batch in range(-40,int(cfg.length)+120,240):
		begin()
		for d in range(batch,batch+240,4):
			var a=path(d)
			var b=path(d+4)
			var da=dir(d).cross(Vector3.UP).normalized()
			var db=dir(d+4).cross(Vector3.UP).normalized()
			var line=asphalt.lightened(rng.randf()*.025)
			for i in [-1,1]:
				ribbon(a,da,b,db,0,i*7.3,0,0,line,asphalt)
				for stripe in [2.8,6.8]:
					if d%12==0||stripe>4:
						ribbon(a,da,b,db,i*stripe,i*(stripe+.12),.012,.012,Color("b2becf"))
				ribbon(a,da,b,db,i*7,i*7.55,.005,.06,Color("e14251") if d%8==0 else Color("eff2ed"))
				ribbon(a,da,b,db,i*7.55,i*7.7,0,.85,Color("101728"),Color("576b86"))
				ribbon(a,da,b,db,i*7.7,i*7.72,.8,.9,pal)
				ribbon(a,da,b,db,i*7.72,i*7.77,.9,1.0,Color("111725"))
				if d%12==0:ribbon(a,da,b,db,i*7.68,i*7.69,.34,.52,GOLD)
				if d%28==0:
					var tip=a+da*i*7.73
					var top=tip+Vector3.UP*7.5
					quad(tip,tip+da*.13,top+da*.13,top,Color("576f87"))
					quad(top,top-da*i*2,top-da*i*2+Vector3.UP*.17,top+Vector3.UP*.17,Color("d5fbff"))
					ribbon(a,da,b,db,i*3,i*6.6,.009,.009,Color("36455b"),line)
				if int(cfg.track) in [1,4,7,8]:
					var u=a+da*i*12
					var v=b+db*i*12
					var high=3+sin(d/23.0)*2+absf(sin(d/63.0))*5
					var next_high=3+sin((d+4)/23.0)*2+absf(sin((d+4)/63.0))*5
					quad(u-Vector3.UP*5,v-Vector3.UP*5,v+Vector3.UP*next_high+db*i*6,u+Vector3.UP*high+da*i*6,Color("182135"),Color("263459"))
					if d%8==0:
						var p=u+da*i*3
						var trunk=p+Vector3.UP*(high-2.4)
						var t=Vector3(.22,0,0)
						quad(p-t,p+t,trunk+t,trunk-t,Color("12162c"))
						for branch in 3:
							var foot=p+Vector3.UP*(high-2+branch*1.7)
							var r=Vector3(2.8-branch*.6,0,0)
							quad(foot-r,foot,foot+Vector3.UP*4,foot+Vector3.UP*4,Color("101d2b"),Color("244052"))
							quad(foot,foot+r,foot+Vector3.UP*4,foot+Vector3.UP*4,Color("0b142c"),Color("152941"))
				elif d%16==0:
					var p=a+da*i*rng.randf_range(25,52)
					var h=rng.randf_range(3,22)
					var rx=Vector3(5,0,0)
					var rz=Vector3(0,0,5)
					quad(p-rx-rz-Vector3.UP*15,p+rx-rz-Vector3.UP*15,p+rx-rz+Vector3.UP*h,p-rx-rz+Vector3.UP*h,Color("151e35"))
					quad(p-rx+rz-Vector3.UP*15,p+rx+rz-Vector3.UP*15,p+rx+rz+Vector3.UP*h,p-rx+rz+Vector3.UP*h,Color("10192b"),Color("28334a"))
					quad(p-rx*i+rz-Vector3.UP*15,p-rx*i-rz-Vector3.UP*15,p-rx*i-rz+Vector3.UP*h,p-rx*i+rz+Vector3.UP*h,Color("141d30"))
					for j in range(-5,int(h),2):
						var win=p+rz+Vector3.UP*j+Vector3(0,0,.05)
						for col in 5:
							if rng.randf()<.34:continue
							var w1=win+Vector3((col-2)*1.78,0,0)
							var tint=pal.darkened(rng.randf_range(.12,.62)) if col%2==0 else Color("db9c62")
							quad(w1-rx*.118,w1+rx*.118,w1+rx*.118+Vector3.UP*.53,w1-rx*.118+Vector3.UP*.53,tint)
							var w2=p-rx*i*1.01+Vector3.UP*j+rz*(col-2)*.36
							quad(w2-rz*.12,w2+rz*.12,w2+rz*.12+Vector3.UP*.53,w2-rz*.12+Vector3.UP*.53,tint.darkened(.34))
		var segment=bake(car_root)
		segment.visibility_range_end=500
		segment.visibility_range_end_margin=25
	for d in [0,cfg.length]:
		var gantry=Node3D.new()
		car_root.add_child(gantry)
		gantry.position=path(d)
		gantry.look_at(path(d+1))
		for side in [-1,1]:
			box(gantry,Vector3(7.5*side,3.5,0),Vector3(.38,7,.46),DARK)
			box(gantry,Vector3(7.5*side,3.5,.3),Vector3(.12,6,.04),pal,true)
		box(gantry,Vector3(0,6.38,0),Vector3(15.35,1.36,.38),DARK)
		box(gantry,Vector3(0,5.75,.21),Vector3(15,.095,.05),pal,true)
		var label=Label3D.new()
		label.text="N I G H T L I N E     /     "+("S T A R T" if d==0 else "F I N I S H")
		label.font=load("res://art/Speed.ttf")
		label.font_size=110
		label.pixel_size=.009
		label.position=Vector3(0,6.36,.21)
		gantry.add_child(label)
		for j in 24:
			box(gantry,Vector3(-6.9+j*.6,.023,.34*(j%2)),Vector3(.6,.018,.34),Color.WHITE,true)

func race(data):
	clear()
	is_garage=false
	cfg=data.cfg
	if cfg.has("arcade"):
		course=Road.new().init(cfg)
		course.scene_settings=library.scenery
		course.build(car_root)
		ride=Chase.new().init(car_root,course,camera)
	else:build_track()
	for i in data.grid.size():
		var info=data.grid[i]
		var car=build_car(library.cars[info.id],i==int(data.you),info.get("paint",{}))
		vehicles.append(car)
		if i!=int(data.you):
			var tag=Label3D.new()
			tag.text=("AI   " if !info.h else "")+info.alias
			tag.font=load("res://art/Speed.ttf")
			tag.font_size=32
			tag.name="RacerTag"
			tag.modulate=Color("fcda83") if !info.h else Color("bafd41")
			tag.position.y=2.15
			tag.billboard=BaseMaterial3D.BILLBOARD_ENABLED
			tag.pixel_size=.011
			car.add_child(tag)
		elif !ride:
			for side in [-1,1]:
				accel_fx.append(box(car,Vector3(side*(.37 if library.cars[info.id].tier>=4 else .61),.23,2.82),Vector3(.095,.055,.94),Color("48eaff"),true))
	camera.fov=68
	drive(data.initial.cars,int(data.you),1,0)

func drive(cars,idx,dt,inputs):
	if is_garage:return
	if ride&&cars[idx].size()>=25:
		ride.follow(cars,idx,dt,inputs,vehicles,tires)
		return
	for i in cars.size():
		var k=cars[i]
		var c=vehicles[i]
		var d=k[0]
		var f=dir(d)
		c.position=road(d,k[1],.026)
		c.look_at(c.position+f)
		c.rotate_object_local(Vector3.UP,-k[4]*.29-k[3]*.011)
		c.rotate_object_local(Vector3.FORWARD,k[3]*.007)
		var gap=d-cars[idx][0]
		c.visible=(gap<190.0&&gap> -10.0)
		if i!=idx:
			var tag=c.get_node("RacerTag")
			tag.visible=gap>1.0&&gap<90.0
			tag.pixel_size=clampf((gap+6.0)*.001,.004,.021)
		for j in 4:
			var tire=tires[4*i+j]
			tire.rotation.x-=dt*k[2]/.353
			if j<2:tire.rotation.y=clampf(-k[3]*.025,-.27,.27)
	var me=cars[idx]
	var boost=(inputs&16&&me[5]>2)||me[8]>0
	for fx in accel_fx:fx.visible=boost
	var back=road(me[0]-6.5,me[1]*.93,2.69)
	camera.position=camera.position.lerp(back,min(1,dt*22))
	camera.look_at(road(me[0]+13,me[1]*.69,.44))
	camera.fov=lerpf(camera.fov,62+me[2]*.092+(7.0 if boost else 0.0),min(1,dt*6))

func _process(dt):
	if is_garage&&hero:
		scene_t+=dt
		hero.rotation.y=garage_angle+.062*sin(scene_t*.59)

