extends Node3D
const Words=preload("res://world_locale.gd")
# Road distance grows toward -Z. Mesh strips give the road, windows and cars a shared frame.
var library: Dictionary
var camera: Camera3D
var vehicles: Array=[]
var english=false
var finishes21={}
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
var scene_t=0.0
var hero: Node3D
var detail={}
var garage_angle=0.0
# 首頁的展示：車慢慢轉、燈會亮、濕地板有倒影
var show_time=-1.
var lamps=[]
var flares=[]
var twin_camera:Camera3D
var accel_fx=[]
var builder=SurfaceTool.new()
const ART=preload("res://art/livery.png")
const GOLD=Color("ffc552")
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
	camera.environment.fog_enabled=false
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
	show_time=-1.;lamps=[];flares=[]
	camera.h_offset=0.;camera.cull_mask=0xFFFFF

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

func flare_glass():
	var glass=StandardMaterial3D.new()
	glass.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
	glass.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
	glass.billboard_keep_scale=true
	glass.no_depth_test=true
	glass.albedo_texture=preload("res://art/ui/flare.png")
	return glass
func shadow(root,r,length,offset,opacity):
	var n=MeshInstance3D.new()
	var b=PlaneMesh.new()
	b.size=Vector2(r,length)
	n.mesh=b
	n.position=Vector3(0,offset,0)
	var m=ShaderMaterial.new()
	var sh=Shader.new()
	sh.code="shader_type spatial; render_mode unshaded,cull_disabled,depth_draw_never; uniform float opacity=1.0; void fragment(){ vec2 v=abs(UV-vec2(0.5))*2.0; ALBEDO=vec3(0.002,0.003,0.01); float d=dot(v*v,v*v); ALPHA=opacity*exp(-3.7*d)*max(0.,1.-d); }"
	m.shader=sh
	m.set_shader_parameter("opacity",opacity)
	n.material_override=m
	root.add_child(n)

const Coach=preload("res://motors/coach.gd")
func build_car(c:Dictionary,high=false,paint={},fit=[],number=-1):
	var chosen=fit if fit is Array&&fit.size() in [5,7] else c.get("kit",[])
	var mods=[]
	for i in library.league.slots.size():
		mods.append(clampi(int(chosen[i]),0,int(library.league.slots[i])-1) if i<chosen.size() else 0)
	c=c.duplicate()
	c.fit=mods
	if number>=0:c.number=number
	c.spray=library.league.palette[mods[0]]
	c.contrast=library.league.trims[mods[0]]
	var root=Coach.assemble(c,high,is_garage,tires)
	var finish_id=int(c.get("finish21",finishes21.get(c.id,0)))
	if c.source=="black21"&&finish_id!=0:
		var paint21=root.get_meta("moving_paint")
		if paint21:
			var gold=finish_id<0
			var tint=Color("10121c") if gold else Color.from_hsv(fposmod(.117*finish_id,.99),.82,.97)
			paint21.set_shader_parameter("pigment",tint)
			paint21.set_shader_parameter("metal",.96)
			paint21.set_shader_parameter("gloss",.98)
			paint21.set_shader_parameter("ink_settings",Vector4(.90 if gold else .64,1. if gold else .23,c.shell.fore*.01,c.shell.hood*.01))
	car_root.add_child(root)
	var gt=int(c.tier)>=4||c.source=="rival"
	var mounts=root.get_meta("mounts")
	root.set_meta("gt",gt)
	if !is_garage&&course:
		for finish in root.get_meta("coats",[]):
			finish.set_shader_parameter("studio",course.vista.panorama)
			finish.set_shader_parameter("horizon",course.vista.params)
			finish.set_shader_parameter("air",course.vista.mist)
			finish.set_shader_parameter("street",1. if course.vista.street else 0.)
			if course.vista.street:
				finish.set_shader_parameter("facades36",course.vista.street.solid.get_shader_parameter("atlas"))
				finish.set_shader_parameter("block36",{3:0.,6:1.,11:1.,17:2.}.get(course.vista.kind,-1.))
	if !is_garage&&!ride:
		shadow(root,c.shell.width*.0148,c.shell.length*.0125,.015,.65)
		if high:shadow(root,c.shell.width*.0113,c.shell.length*.0103,.023,.81)
	var guest=int(c.get("guest",-1))
	if guest>=0:
		apply_wrap(root,c,int(library.guests[guest].sheet),1.)
	elif !paint.is_empty()&&!c.get("clay",false)&&!c.get("primer",false):
		var v=library.decals.get(paint.decal,{})
		if v.get("fullWrap",false):
			apply_wrap(root,c,int(v.sheet),float(paint.alpha))
		elif v:
			var area=int(paint.position)
			var mat=root.get_meta("moving_paint")
			var anchor:Vector3=[mounts.Bonnet,mounts.Door,mounts.Canopy,mounts.Trunk][area]
			anchor+=Vector3(0,0,paint.x*c.shell.base*.00175) if area==1 else Vector3(paint.x*c.shell.width*.00147,0,0)
			var rad=deg_to_rad(paint.angle)
			var size=[.76,.56,.66,.36][area]*paint.scale
			if v.has("sheet"):
				mat.set_shader_parameter("badge_map",Prints.sheet(int(v.sheet)))
				mat.set_shader_parameter("badge_grid",Vector2(3.,2.))
				mat.set_shader_parameter("badge_tile",Vector4(int(v.tile)%3,int(v.tile)/3,paint.alpha,c.shell.belt*.01))
			else:
				mat.set_shader_parameter("badge_map",ART)
				mat.set_shader_parameter("badge_tile",Vector4(int(v.theme)%4,floorf(float(v.theme)/4.),paint.alpha,c.shell.belt*.01))
			mat.set_shader_parameter("badge_center",Vector4(anchor.x,anchor.y,anchor.z,float(area+1)))
			mat.set_shader_parameter("badge_layout",Vector4(cos(rad),sin(rad),(-1. if paint.mirror else 1.)/size,1.21/size))
			mat.set_shader_parameter("badge_tint",Color.WHITE.lerp(Color(v.color),.05*v.shape))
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

const Prints=preload("res://paddock.gd")
func apply_wrap(root,c,index,opacity):
	var plan=c.shell
	var ink=Prints.sheet(index)
	var paint=root.get_meta("moving_paint")
	var surfaces=[paint]
	if root.has_meta("tail_coat")&&root.get_meta("tail_coat").shader.resource_path!="res://motors/trim29.gdshader":
		surfaces.append(root.get_meta("tail_coat"))
	for finish in surfaces:
		finish.set_shader_parameter("badge_map",ink)
		finish.set_shader_parameter("badge_center",Vector4(0.,0.,0.,5.))
		finish.set_shader_parameter("badge_tile",Vector4(2.,1.,opacity,plan.belt*.01))
		finish.set_shader_parameter("panels",Vector4(plan.width*.005,plan.belt*.01,plan.base*.005,plan.hood*.01))
		finish.set_shader_parameter("ink_settings",Vector4(0.,0.,plan.fore*.01,plan.aft*.01))

func garage(c,paint={},zoom=false,fit=[],wrap_id=0):
	c=c.duplicate()
	c.film=wrap_id
	clear()
	is_garage=true
	hero=build_car(c,true,paint,fit)
	camera.fov=(34.5 if !zoom else 40)+maxf(0.,float(c.shell.length)-461.)*.045
	camera.position=cam_base
	camera.look_at(Vector3(-1.43,.757,1.415) if !zoom else Vector3(1.28,.39,-1.28))
	var plan=c.shell
	var coat=hero.get_meta("coats").filter(func(m):return m.get_shader_parameter("enamel")==1.)
	var tint=Color(c.color) if coat.is_empty() else coat[0].get_shader_parameter("pigment")
	for reverse in [false,true]:
		if reverse&&RenderingServer.get_current_rendering_method()=="gl_compatibility":continue
		var floor_pass=MeshInstance3D.new()
		var finish=ShaderMaterial.new()
		finish.shader=preload("res://motors/polished_floor.gdshader")
		finish.set_shader_parameter("mirror_pass",reverse)
		if reverse:
			floor_pass.mesh=hero.get_meta("reflection_mesh")
			floor_pass.scale=Vector3(1.,-.78,1.)
			finish.render_priority=-4
			finish.set_shader_parameter("body_color",tint)
		else:
			var surface=PlaneMesh.new()
			surface.size=Vector2(plan.width*.01+3.,plan.length*.01+3.)
			floor_pass.mesh=surface
			finish.render_priority=-3
			finish.set_shader_parameter("contact_map",Coach.response())
			finish.set_shader_parameter("footprint",Vector4(plan.width*.005,plan.base*.005,plan.fore*.01,plan.aft*.01))
			finish.set_shader_parameter("half_track",Vector2(absf(tires[0].position.x),absf(tires[2].position.x)))
		floor_pass.name="FloorMirror" if reverse else "FloorShade"
		floor_pass.material_override=finish
		floor_pass.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hero.add_child(floor_pass)
	garage_angle=.07
	hero.rotation.y=garage_angle

# 首頁主角。tx 是車子中心的左右位置，ty 是輪胎著地的高度，wide 是車佔畫面寬度的比例（都是 0 到 1）。
const SHOW_FOV=26.
const EYE=1.22
func showpiece(c,paint,fit,wrap_id,ratio,tx,ty,wide):
	garage(c,paint,false,fit,wrap_id)
	var plan=c.shell
	var span=plan.length*.01*.80+plan.width*.01*.56
	var lens=2.*tan(deg_to_rad(SHOW_FOV*.5))
	var far=span/(wide*lens*ratio)
	# 眼睛離地 1.22 公尺，像蹲在車旁邊看。
	var sky=ty-EYE/(lens*far)
	camera.fov=SHOW_FOV
	camera.position=Vector3(far,EYE,0.)
	camera.rotation=Vector3(-atan((.5-sky)*lens),PI*.5,0.)
	camera.h_offset=-(tx-.5)*lens*ratio*far
	garage_angle=-.80
	hero.rotation.y=garage_angle
	show_time=0.
	light_up()
	return sky
# 倒影用的第二台車：同一份模型上下顛倒，只給倒影鏡頭看。
func mirror(eye:Camera3D):
	var twin=hero.duplicate()
	for part in twin.get_children():
		if part.name in ["FloorMirror","FloorShade"]:part.free()
	twin.transform=Transform3D(Basis.from_scale(Vector3(1.,-1.,1.)),Vector3.ZERO)
	twin.name="Twin"
	hero.add_child(twin)
	for part in twin.find_children("*","VisualInstance3D",true,false):
		part.layers=2
		if part.has_meta("front"):flares.append(part)
	var fake=hero.get_node_or_null("FloorMirror")
	if fake:fake.visible=false
	camera.cull_mask=0xFFFFF&~2
	twin_camera=eye
	eye.cull_mask=2
	eye.environment=camera.environment
	follow_eye()
func drop_mirror():
	if !hero:return
	var twin=hero.get_node_or_null("Twin")
	if twin:
		flares=flares.filter(func(f):return !twin.is_ancestor_of(f))
		twin.free()
	twin_camera=null
	camera.cull_mask=0xFFFFF
	var fake=hero.get_node_or_null("FloorMirror")
	if fake:fake.visible=true
func follow_eye():
	if !is_instance_valid(twin_camera):return
	twin_camera.fov=camera.fov;twin_camera.near=camera.near;twin_camera.far=camera.far
	twin_camera.h_offset=camera.h_offset
	twin_camera.transform=camera.transform
# 燈具材質調亮，再在車身模型真正的燈位放鏡頭眩光。
func light_up():
	for finish in hero.get_meta("coats"):
		var glow=finish.get_shader_parameter("lamp")
		if glow!=null&&glow>0.:lamps.append([finish,float(glow)])
	var shell=hero.get_node_or_null("Coachwork")
	if !shell:return
	var mesh=shell.mesh
	for i in mesh.get_surface_count():
		var kind=mesh.surface_get_material(i).resource_name
		if kind not in ["day","led"]:continue
		# 車頭有好幾條燈，取最前面那一組，光才會從大燈出來。
		var front=kind=="day"
		var points=[]
		var tip=INF if front else -INF
		for p in mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
			if p.x>0.:points.append(p);tip=minf(tip,p.z) if front else maxf(tip,p.z)
		var wide=0.
		for p in points:
			if absf(p.z-tip)<.10:wide=maxf(wide,p.x)
		var at=Vector3.ZERO
		var n=0
		for p in points:
			if absf(p.z-tip)<.10&&p.x>wide*.66:at+=p;n+=1
		if !n:continue
		at=at/n+Vector3(0.,0.,-.02 if front else .02)
		for side in [-1.,1.]:
			var flare=MeshInstance3D.new()
			var glass=flare_glass()
			glass.albedo_color=Color("dfeeff") if front else Color("ff2430")
			flare.mesh=QuadMesh.new()
			flare.material_override=glass
			flare.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			flare.position=at*Vector3(side,1.,1.)
			flare.set_meta("size",2.7 if front else 1.6)
			flare.set_meta("front",front)
			hero.add_child(flare)
			flares.append(flare)
# 進首頁半秒後燈閃兩下再亮，之後輕輕呼吸。
func lamp_level(t):
	if t<.45:return 0.
	if t<.56:return 1.3
	if t<.68:return .12
	return minf(1.,.4+(t-.68)*2.4)*(1.+.07*sin(t*1.5))
func show_step(dt):
	show_time+=dt
	var level=lamp_level(show_time)
	for x in lamps:x[0].set_shader_parameter("lamp",x[1]*(.35+1.75*level))
	hero.rotation.y=garage_angle-.42*sin(show_time*.17)
	var toward=(hero.global_basis*Vector3.FORWARD).dot((camera.global_position-hero.global_position).normalized())
	for flare in flares:
		# 燈正對著鏡頭才會眩光，側面看就收掉。
		var facing=smoothstep(.05,.62,toward if flare.get_meta("front") else -toward)
		var glow=level*minf(1.,facing*2.)
		flare.material_override.albedo_color.a=minf(1.,glow)*.86
		flare.scale=Vector3.ONE*flare.get_meta("size")*(.35+.65*facing)
		flare.visible=glow>.03
	follow_eye()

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
		label.text="NIGHTLINE     "+(Words.text("起點","Start",english) if d==0 else Words.text("終點","Finish",english))
		label.font=load("res://art/Speed.ttf")
		label.font_size=110
		label.pixel_size=.009
		label.position=Vector3(0,6.36,.21)
		gantry.add_child(label)
		for j in 24:
			box(gantry,Vector3(-6.9+j*.6,.023,.34*(j%2)),Vector3(.6,.018,.34),Color.WHITE,true)

# 車頂名牌。模擬端給的 alias 是代號，畫面上改放車手的名字。
func racer(info,i):
	if info.has("guest"):return Words.pair(library.guests[int(info.guest)].name,english)
	if info.get("police",false):return Words.pair(["警車 %d","Police %d"],english)%i
	if !info.has("npc"):return Words.pair(["玩家 %d","Player %d"],english)%(i+1)
	var who=Words.pair(library.npc[int(info.npc)].name,english)
	if info.get("lead",false):return "#"+str(library.stories.roster[int(info.npc)].code)+"   "+who
	if info.has("ally"):return Words.pair(["隊友   ","Teammate   "] if info.ally else ["對手   ","Rival   "],english)+who
	return who

func race(data):
	clear()
	is_garage=false
	cfg=data.cfg
	if cfg.has("arcade"):
		course=Road.new().init(cfg)
		course.scene_settings=library.scenery
		course.english=english
		course.build(car_root)
		ride=Chase.new().init(car_root,course,camera)
	else:build_track()
	for i in data.grid.size():
		var info=data.grid[i]
		var entry=library.cars[info.id].duplicate()
		if info.has("guest"):entry.guest=info.guest
		entry.film=info.get("film",0)
		if info.has("finish21"):entry.finish21=info.finish21
		if info.get("police",false):entry.mark="PATROL";entry.film=5
		var car=build_car(entry,i==int(data.you),info.get("paint",{}),info.get("kit",[]),int(info.get("number",-1)))
		vehicles.append(car)
		if i!=int(data.you):
			var tag=Label3D.new()
			tag.text=racer(info,i)
			tag.font=load("res://art/Speed.ttf")
			tag.font_size=32
			tag.name="RacerTag"
			tag.layers=4
			tag.no_depth_test=true
			tag.render_priority=6;tag.outline_render_priority=5
			tag.modulate=Color("f5ff63") if info.get("lead",false) else (Color("fcda83") if !info.h else Color("bafd41"))
			if info.get("ally",false):tag.modulate=Color("5af9ff")
			if info.get("police",false):tag.modulate=Color("8fcaff")
			tag.position.y=2.15
			tag.billboard=BaseMaterial3D.BILLBOARD_ENABLED
			tag.pixel_size=.011
			car.add_child(tag)
		elif !ride:
			for side in [-1,1]:
				accel_fx.append(box(car,car.get_meta("mounts")["JetL" if side<0 else "JetR"]+Vector3.BACK*.46,Vector3(.095,.055,.94),Color("48eaff"),true))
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
			var phase=fposmod(tire.get_meta("phase",0.)-dt*k[2]/.355,TAU)
			tire.set_meta("phase",phase)
			Coach.roll(tire,clampf(-k[3]*.025,-.27,.27) if j<2 else 0.,phase)
		var stop_lamp=c.get_meta("stop_lamp")
		if stop_lamp:stop_lamp.set_shader_parameter("lamp",2.5 if i==idx&&inputs&12 else .72)
	var me=cars[idx]
	var boost=(inputs&16&&me[5]>2)||me[8]>0
	for fx in accel_fx:fx.visible=boost
	var back=road(me[0]-6.5,me[1]*.93,2.69)
	camera.position=camera.position.lerp(back,min(1,dt*22))
	camera.look_at(road(me[0]+13,me[1]*.69,.44))
	camera.fov=lerpf(camera.fov,62+me[2]*.092+(7.0 if boost else 0.0),min(1,dt*6))

func _process(dt):
	if is_garage&&hero&&show_time>=0.:show_step(minf(dt,.1));return
	if is_garage&&hero:
		scene_t+=dt
		hero.rotation.y=garage_angle+.062*sin(scene_t*.59)


func exchange21(details):
	var car=library.cars[details.id].duplicate()
	car.film=details.get("film",0)
	car.finish21=details.get("finish21",0)
	var old=vehicles[0]
	var next=build_car(car,true,details.get("paint",{}),details.get("kit",[]))
	var wheels=tires.slice(tires.size()-4)
	tires.resize(tires.size()-4)
	for j in 4:tires[j]=wheels[j]
	next.transform=old.transform
	vehicles[0]=next
	old.visible=false
	old.queue_free()
	ride.wheel_marks=[]
	ride.footprints[0]=[]
