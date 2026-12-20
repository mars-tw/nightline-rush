extends RefCounted
# Camera is a spring-mounted chase rig. It follows velocity and looks across the apex,
# across the car's line of travel.
var root:Node3D
var route
var camera:Camera3D
var boom=0.
var pan=0.
var lean=0.
var push=0.
var kick=0.
var impact=0.
var last_gear=1
var time=0.
var ribbon:ImmediateMesh
var smoke:ImmediateMesh
var glow:ImmediateMesh
var stripes:Array=[]
var puffs:Array=[]
var sparks:Array=[]
var rng=RandomNumberGenerator.new()
var last_speed=0.
var acceleration=0.
var swing=0.
var init_done=false
var last_puff=-1.
var last_spark=-1.
var wheel_marks=[]
var yaw_angles=[]
var dash=0.
var footprints=[]
var springs=[]
var occlusion:ImmediateMesh
var release=0.
var rolling=0.

func vessel(additive:bool):
	var draw=MeshInstance3D.new()
	var mesh=ImmediateMesh.new()
	draw.mesh=mesh
	draw.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	draw.extra_cull_margin=250
	var m=StandardMaterial3D.new()
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo=true
	m.vertex_color_is_srgb=true
	m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	m.depth_draw_mode=BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.render_priority=2 if additive else 1
	if additive:m.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
	draw.material_override=m
	root.add_child(draw)
	return mesh

func init(parent,track,cam):
	root=parent;route=track;camera=cam
	rng.seed=int(track.cfg.seed)+119
	occlusion=vessel(false)
	ribbon=vessel(false)
	smoke=vessel(false)
	glow=vessel(true)
	return self

func follow(cars,idx,dt,input,vehicles,tires):
	dt=clampf(dt,.001,.10)
	time+=dt
	var me=cars[idx]
	var dist:float=me[0]
	var v:float=me[2]
	var ratio=clampf((v-9.)/64.,0.,1.22)
	var boost:float=me[16]
	var curve:float=route.curve(dist+5.)
	var slip:float=me[4]
	var acc=clampf((v-last_speed)/dt,-36.,30.)
	last_speed=v
	acceleration=lerpf(acceleration,acc,1.-exp(-dt*11.))
	if int(me[19])>last_gear:kick=.38
	last_gear=int(me[19])
	kick*=exp(-dt*10.)
	impact=lerpf(impact,float(me[17]),1.-exp(-dt*29.))
	# Preserve the car's lateral momentum but cap the lens offset on the track edge.
	var desired_pan=clampf(me[3]*.078+slip*.77,-1.32,1.32)
	release=lerpf(release,1. if me[21]>0 else 0.,1.-exp(-dt*(16. if me[21]>0 else 6.)))
	var bank=route.right(dist)
	dash=lerpf(dash,boost,1.-exp(-dt*(13. if boost>dash else 5.2)))
	pan=lerpf(pan,desired_pan,1.-exp(-dt*6.))
	lean=lerpf(lean,clampf(curve*v*.038+.028*slip+.0025*me[3],-.073,.073),1.-exp(-dt*7.4))
	boom=lerpf(boom,float(me[1]),1.-exp(-dt*6.4)) if init_done else float(me[1])
	var yaw=route.heading(dist-1.)
	# Aim the camera forward through the corner. Use unwrapped tangent angles.
	var ahead=route.heading(dist+16.+ratio*13.)
	swing=lerpf(swing,clampf(ahead-yaw,-.48,.48),1.-exp(-dt*6.2))
	var lateral=clampf(boom-me[1],-1.7,1.7)
	var back=5.95-ratio*.18+dash*.34+absf(slip)*.33+release*.13
	var lift=1.95-ratio*.28-dash*.11+absf(slip)*.19+acceleration*.002-release*.061
	var flutter=ratio*ratio*(.004+dash*.011)
	var bump=sin(time*51.)*flutter+sin(time*79.)*impact*.085
	var side=clampf(me[1]+lateral*.23-pan*.58-swing*1.48,-6.62,6.62)
	var rig=route.loc(dist-back,side,lift+bump)
	rig+=bank*(impact*.21*sin(64.*time)+kick*.045)
	camera.position=rig
	var look=route.loc(dist+6.7,me[1]*.91+me[3]*.048+swing*1.85,.51+ratio*.036-dash*.03)
	camera.look_at(look)
	camera.rotate_object_local(Vector3.FORWARD,lean+impact*.028*sin(time*62.))
	var f=53.5+ratio*10.4+dash*7.8+kick*1.6+absf(slip)*2.5+release*1.8
	camera.fov=lerpf(camera.fov,f,1.-exp(-dt*9.2)) if init_done else f
	occlusion.clear_surfaces()
	occlusion.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in cars.size():
		var k=cars[i]
		var c=vehicles[i]
		var d:float=k[0]
		if i==yaw_angles.size():yaw_angles.append(k[14])
		yaw_angles[i]=lerpf(yaw_angles[i],k[14],1.-exp(-dt*(11. if absf(k[4])>.1 else 17.)))
		if i==springs.size():
			springs.append([Vector3.ZERO,Vector3.ZERO,0.])
			footprints.append([])
		var gap=d-dist
		c.visible=gap>-8.0&&gap<187.
		# A chasing rival behind our bumper must never pass through the chase lens.
		if i!=idx&&gap< -2.5&&absf(k[1]-side)<1.92:c.visible=false
		if !c.visible:continue
		for paint in c.get_meta("coats",[]):
			paint.set_shader_parameter("travel",d)
			paint.set_shader_parameter("covered",1. if route.underground(d) else 0.)
		if i!=idx:
			var tag=c.get_node("RacerTag")
			tag.visible=gap>2.45&&gap<72.0
			tag.pixel_size=clampf((gap+6.0)*.00089,.004,.019)
			tag.position.y=1.85
		seat(c,k,i,tires,dt,i==idx)
	occlusion.surface_end()
	if !route.compact:
		var tails=PackedVector4Array()
		for i in cars.size():
			if i==idx:continue
			var car=cars[i]
			if absf(car[0]-dist)<132.:
				tails.append(Vector4(car[1],car[0],car[16],0))
		while tails.size()<5:tails.append(Vector4(0,-800,0,0))
		route.mat.set_shader_parameter("traffic",tails)
	route.update(me,input)
	effects(me,vehicles[idx],input,dt,cars,idx,vehicles)
	init_done=true

func quad(surface,a,b,c,d,tint,tail):
	surface.surface_set_color(tint)
	surface.surface_add_vertex(a);surface.surface_add_vertex(b)
	surface.surface_set_color(tail)
	surface.surface_add_vertex(c);surface.surface_add_vertex(c);surface.surface_add_vertex(d)
	surface.surface_set_color(tint);surface.surface_add_vertex(a)

func soft(mesh,p,r,u,c):
	for step in range(10):
		var a=TAU*step/10.
		var b=TAU*(step+1)/10.
		mesh.surface_set_color(c);mesh.surface_add_vertex(p)
		mesh.surface_set_color(Color(c,0.0))
		mesh.surface_add_vertex(p+r*cos(a)+u*sin(a))
		mesh.surface_add_vertex(p+r*cos(b)+u*sin(b))

func effects(k,car,inputs,dt,pack,player,vehicles):
	var d:float=k[0]
	var skid=clampf(float(k[23]),0.,1.)
	var right=camera.basis.x
	var up=camera.basis.y
	var origin=car.global_position
	var rear=car.basis.z
	var axle=car.basis.x
	var brake:bool=(inputs&12)!=0
	var shell=car.get_node("Suspension")
	var throttle:float=k[16]
	var mark:bool=skid>.18||brake&&k[2]>12
	if mark:
		var tyres=[footprints[player][2]+Vector3.UP*.014,footprints[player][3]+Vector3.UP*.014]
		if wheel_marks&&tyres[0].distance_to(wheel_marks[0])<8:
			stripes.append([time,wheel_marks,tyres])
		wheel_marks=tyres
		if time-last_puff>.026:
			for side in [-1,1]:
				var patch=tyres[0 if side<0 else 1]
				puffs.append([time,patch+Vector3.UP*.10,Vector3(0,1.16,0)+rear*.62+axle*(.85*side+rng.randf_range(-.5,.5)),rng.randf_range(.55,.93),.24+.51*skid])
			last_puff=time
	else:wheel_marks=[]  # Older stripes still own the previous tyre pair.
	if absf(impact)>.29&&time-last_spark>.115:
		last_spark=time
		for i in 12:
			sparks.append([time,origin+rear*1.0+axle*signf(impact)+Vector3.UP*.42,
				rear*rng.randf_range(3,17)+Vector3.UP*rng.randf_range(1,4)+axle*rng.randf_range(-2.,2.)])
	while stripes.size()&&time-stripes[0][0]>2.6:stripes.pop_front()
	while puffs.size()&&time-puffs[0][0]>.95:puffs.pop_front()
	while sparks.size()&&time-sparks[0][0]>.41:sparks.pop_front()
	ribbon.clear_surfaces()
	if stripes:
		ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		for stripe in stripes:
			var a=1.-(time-stripe[0])/2.61
			for j in 2:
				var p=stripe[1][j]
				var q=stripe[2][j]
				var r=Vector3.UP.cross(q-p).normalized()*.122
				var col=Color(.018,.019,.03,.66*a)
				quad(ribbon,p+r,p-r,q-r,q+r,col,col)
		ribbon.surface_end()
	smoke.clear_surfaces()
	if puffs.size()>0:
		smoke.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		for puff in puffs:
			var t=time-puff[0]
			var r=.48+t*2.83
			var p=puff[1]+t*puff[2]
			var opacity=maxf(0.,(1.-t/puff[3]))*puff[4]
			soft(smoke,p,right*r*1.54,up*r*.85,Color(.72,.79,.91,opacity*.74))
			soft(smoke,p+up*.23+right*r*.40,right*r*.82,up*r*.69,Color(.62,.71,.82,opacity*.49))
		smoke.surface_end()
	glow.clear_surfaces()
	glow.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1,1]:
		var emitter=shell.to_global(Vector3(side*.574,.628,2.407))
		var strength=.85 if brake else .28
		soft(glow,emitter,right*.59,up*.106,Color(1.,.033,.016,strength))
		soft(glow,emitter,right*.86,up*.032,Color(1.,.13,.045,strength*.91))
		if throttle>.01||kick>.15:
			var tip=shell.to_global(Vector3(side*(.43 if car.get_meta("gt",false) else .61),.237,2.46))
			var fire=maxf(throttle,kick*1.15)
			var dir=rear*fire*(.87+.19*sin(76.*time+side))
			var tint=Color("28ceff") if throttle>.1 else Color("ff9223")
			soft(glow,tip,right*.43*fire,up*.25*fire,Color(tint,.87))
			for r in [up*.091,right*.103]:
				quad(glow,tip+r,tip-r,tip+dir*1.37,tip+dir*1.37,Color(tint,.85),Color(tint,0))
				quad(glow,tip+r*.49,tip-r*.49,tip+dir*.6,tip+dir*.6,Color(.93,1,1,.98),Color(tint,.2))
	for i in vehicles.size():
		var opponent=vehicles[i]
		if i==player||!opponent.visible||pack[i][0]<d+1.||pack[i][0]>d+58.:continue
		for side in [-1,1]:
			var p=opponent.get_node("Suspension").to_global(Vector3(side*.59,.625,2.43))
			soft(glow,p,right*.58,up*.17,Color(1.,.028,.013,.51))
			if pack[i][16]>.05:
				var tip=opponent.get_node("Suspension").to_global(Vector3(side*(.43 if opponent.get_meta("gt",false) else .61),.244,2.44))
				soft(glow,tip,right*.37,up*.26,Color(.046,.65,1.,.89))
				quad(glow,tip+up*.089,tip-up*.089,tip+opponent.basis.z*.84,tip+opponent.basis.z*.84,Color(.5,.93,1.,.94),Color(.1,.45,1.,0.))
	for spark in sparks:
		var t=time-spark[0]
		var point=spark[1]+spark[2]*t-Vector3.UP*6*t*t
		var q=point-spark[2]*.062
		quad(glow,point+up*.017,point-up*.017,q,q,Color(1,.73,.09,max(0.,1.-t*2.4)),Color(1,.26,.04,.04))
	glow.surface_end()


func seat(c,k,i,tires,dt,hero):
	var d:float=k[0]
	var scale3:Vector3=c.get_meta("dimensions")
	var origin:Vector3=route.loc(d,k[1])
	var tangent:Vector3=(route.center(d+1.)-route.center(d-1.)).normalized()
	var up:Vector3=route.right(d).cross(tangent).normalized()
	var forward=tangent.rotated(up,-yaw_angles[i])
	var axis=forward.cross(up).normalized()
	var patches=[]
	var avg=0.
	for j in 4:
		var rest:Vector3=tires[4*i+j].get_meta("rest")*scale3
		var p=origin+axis*rest.x-forward*rest.z
		p.y=route.asphalt_y(p,d+(p-origin).dot(tangent))
		patches.append(p)
		avg+=p.y*.25
	var across:Vector3=patches[1]-patches[0]+patches[3]-patches[2]
	var ahead:Vector3=patches[0]+patches[1]-patches[2]-patches[3]
	up=across.cross(ahead).normalized()
	forward=up.cross(across).normalized()
	axis=forward.cross(up).normalized()
	var middle:Vector3=(patches[0]+patches[1]+patches[2]+patches[3])*.25
	origin.y=avg-((origin-middle)*Vector3(1,0,1)).dot(up)/up.y
	c.transform=Transform3D(Basis(axis*scale3.x,up*scale3.y,-forward*scale3.z),origin)
	footprints[i]=patches
	var st=springs[i]
	var load=clampf(k[15]*.017+route.curve(d)*k[2]*.028,-.031,.031)
	var pitch=clampf(acceleration*.00112,-.023,.021)-kick*.026 if hero else 0.
	var target=Vector3(pitch,-.004-absf(load)*.21,-load)
	# Critically damped sprung mass with bounded substeps, independent of wheel contact.
	var steps=maxi(1,ceili(dt*100))
	var step=dt/steps
	for n in steps:
		st[1]+=((target-st[0])*384.-st[1]*31.)*step
		st[0]+=st[1]*step
	var body=c.get_node("Suspension")
	body.rotation=Vector3(st[0].x,0.,st[0].z)
	body.position.y=st[0].y
	st[2]=fposmod(st[2]+dt*k[2],100000.)
	soft(occlusion,origin+up*.024,axis*1.75,forward*3.75,Color(.005,.006,.019,.98))
	for j in 4:
		var tire=tires[4*i+j]
		var radius:float=tire.get_meta("rest").y*scale3.y
		var patch:Vector3=patches[j]
		var steering=clampf(-k[15]*.26+k[4]*.50,-.54,.54) if j<2 else 0.
		tire.position=c.to_local(patch+up*(radius-.003))
		tire.basis=Basis(Vector3.UP,steering)*Basis(Vector3.RIGHT,-st[2]/radius)
		soft(occlusion,patch+up*.013,axis*.41,forward*.62,Color(.003,.005,.01,.98))
		soft(occlusion,patch+up*.022-axis*.55*signf(j%2-.5),axis*1.06,forward*1.8,Color(.003,.005,.01,.87))

