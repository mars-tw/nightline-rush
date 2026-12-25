extends RefCounted
const Coach=preload("res://motors/coach.gd")
# Camera is a spring-mounted chase rig. It follows velocity and looks across the apex,
# across the car's line of travel.
var root:Node3D
var route
var camera:Camera3D
var boom=0.
var pan=0.
var lean=0.
var kick=0.
var impact=0.
var last_gear=1
var time=0.
var ribbon:ImmediateMesh
var smoke:ImmediateMesh
var glow:ImmediateMesh
var jets
var stripes:Array=[]
var puffs:Array=[]
var sparks:Array=[]
var rng=RandomNumberGenerator.new()
var last_speed=0.
var acceleration=0.
var swing=0.
var init_done=false
var last_puff=-1.
var puff_spot=Vector3.INF
var last_spark=-1.
var wheel_marks=[]
var yaw_angles=[]
var dash=0.
var footprints=[]
var springs=[]
var occlusion:ImmediateMesh
var release=0.
var rolling=0.
var withdrawn21=[]
var drift_pull=0.
var exit_lens=0.
# 路面倒影的鏡頭：把追車鏡頭對著路面翻到下面去
var eye:Camera3D
# 畫面高度幾點，名牌用它換算成固定大小
var field_height=390.
const TAG_POINTS=13.
# 倒數的大數字在畫面正中間，那時候先不掛名字
var names=true
const TAG_REACH=26.

static func film(additive):
	var m=StandardMaterial3D.new()
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo=true
	m.vertex_color_is_srgb=true
	m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	m.depth_draw_mode=BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.render_priority=2 if additive else 1
	if additive:m.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
	return m
func vessel(additive:bool):
	var draw=MeshInstance3D.new()
	var mesh=ImmediateMesh.new()
	draw.mesh=mesh
	draw.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	draw.extra_cull_margin=250
	draw.material_override=film(additive)
	root.add_child(draw)
	return mesh

func init(parent,track,cam):
	root=parent;route=track;camera=cam
	rng.seed=int(track.cfg.seed)+119
	occlusion=vessel(false)
	ribbon=vessel(false)
	smoke=vessel(false)
	glow=vessel(true)
	jets=load("res://jet24.gd").new().setup(root)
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
	var drift_target=absf(slip)*smoothstep(12.,43.,v)
	drift_pull=lerpf(drift_pull,drift_target,1.-exp(-dt*(10. if drift_target>drift_pull else 5.5)))
	exit_lens=lerpf(exit_lens,1. if me[21]>0&&boost>.8 else 0.,1.-exp(-dt*12.))
	var desired_pan=clampf(me[3]*.083+slip*.94,-1.48,1.48)
	release=lerpf(release,1. if me[21]>0 else 0.,1.-exp(-dt*(16. if me[21]>0 else 6.)))
	var bank=route.right(dist)
	dash=lerpf(dash,boost,1.-exp(-dt*(13. if boost>dash else 5.2)))
	pan=lerpf(pan,desired_pan,1.-exp(-dt*6.))
	lean=lerpf(lean,clampf(curve*v*.038+.028*slip+.0025*me[3],-.073,.073),1.-exp(-dt*7.4))
	boom=lerpf(boom,float(me[1]),1.-exp(-dt*6.4)) if init_done else float(me[1])
	var yaw=route.heading(dist-1.)
	# Aim the camera forward through the corner. Use unwrapped tangent angles.
	var ahead=route.heading(dist+15.+ratio*16.+drift_pull*7.)
	swing=lerpf(swing,clampf(ahead-yaw,-.48,.48),1.-exp(-dt*6.2))
	var lateral=clampf(boom-me[1],-1.7,1.7)
	var back=5.64-ratio*.34+dash*.22+drift_pull*.37+release*.13
	var lift=1.79-ratio*.27-dash*.09+drift_pull*.32+acceleration*.002-release*.042
	var flutter=ratio*ratio*(.003+dash*.005)
	var bump=sin(time*51.)*flutter+sin(time*79.)*impact*.085
	var side=clampf(me[1]+lateral*.23-pan*.69-swing*1.64,-6.62,6.62)
	var rig=route.loc(dist-back,side,lift+bump)
	rig+=bank*(impact*.21*sin(64.*time)+kick*.045)
	camera.position=rig
	var look=route.loc(dist+6.7,me[1]*.91+me[3]*.044+swing*(2.38+drift_pull*.64),.51+ratio*.036-dash*.03)
	camera.look_at(look)
	camera.rotate_object_local(Vector3.FORWARD,lean+impact*.028*sin(time*62.))
	var f=minf(76.,52.8+ratio*12.4+dash*8.4+kick*.95+drift_pull*2.9+release*1.3+exit_lens*1.8)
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
		c.visible=gap>-8.0&&gap<187.&&i not in withdrawn21
		# A chasing rival behind our bumper must never pass through the chase lens.
		if i!=idx&&gap< -2.5&&absf(k[1]-side)<1.92:c.visible=false
		# 已經落到後面、只剩車尾貼在鏡頭邊的，不畫出來擋住搖桿和按鍵。
		if i!=idx&&gap< -1.8&&absf(k[1]-side)<4.6:c.visible=false
		if !c.visible:continue
		var stop_lamp=c.get_meta("stop_lamp")
		var braking=(input&12)!=0 if i==idx else k[2]<c.get_meta("last_pace",k[2])-dt*5.
		c.set_meta("last_pace",k[2])
		if stop_lamp:
			var pulse=route.cfg.has("black21")&&route.cfg.black21.mode=="hunt"&&i!=idx
			stop_lamp.set_shader_parameter("lamp",(3. if sin(time*19+i)>0. else .28) if pulse else (2.5 if braking else .72))
		var covered=route.underground(d)
		if covered!=c.get_meta("covered",false):
			c.set_meta("covered",covered)
			for paint in c.get_meta("coats",[]):paint.set_shader_parameter("covered",float(covered))
		var clearcoat=c.get_meta("moving_paint")
		if clearcoat:
			clearcoat.set_shader_parameter("travel",d)
			if c.has_meta("tail_coat"):c.get_meta("tail_coat").set_shader_parameter("travel",d)
			var water=route.wetness(d) if !covered else 0.
			var hue=route.color.srgb_to_linear()
			clearcoat.set_shader_parameter("light_bank",Vector4(hue.r,hue.g,hue.b,water))
		# 先把車擺好再算名字，大小和位置才是這一格的
		seat(c,k,i,tires,dt,i==idx)
		if i!=idx:
			var tag=c.get_node("RacerTag")
			# 名字只給近的車，字固定 13 點，不會縮到看不清楚。
			tag.visible=names&&gap>2.45&&gap<TAG_REACH
			if tag.visible:
				# 甩尾時鏡頭會轉，前面的車也可能暫時在鏡頭後面，那就不寫名字
				var reach=-camera.to_local(tag.global_position).z
				if reach<.6:tag.visible=false
				reach=maxf(.6,reach)
				tag.pixel_size=TAG_POINTS/tag.font_size*reach*2.*tan(deg_to_rad(camera.fov*.5))/field_height
				# 越遠字相對越高，整行抬到車頂上面，才不會被車身或路面切掉。
				tag.position.y=1.42+.62*tag.font_size*tag.pixel_size
				tag.modulate.a=clampf((TAG_REACH-gap)/5.,0.,1.);tag.outline_modulate.a=tag.modulate.a
	occlusion.surface_end()
	if names:part_names(cars,vehicles,idx,dist)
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
	if is_instance_valid(eye):under(dist)
	effects(me,vehicles[idx],input,dt,cars,idx,vehicles)
	init_done=true

# 起跑時五台車擠在一起，名字會疊成一團。近的先寫，和前面寫過的疊到就先不寫。
func part_names(cars,vehicles,idx,dist):
	var order=[]
	for i in cars.size():
		if i==idx||!vehicles[i].visible:continue
		var tag=vehicles[i].get_node("RacerTag")
		if tag.visible:order.append([cars[i][0]-dist,tag])
	if order.size()<2:return
	order.sort_custom(func(a,b):return a[0]<b[0])
	var tall=2.*tan(deg_to_rad(camera.fov*.5))
	var taken=[]
	for item in order:
		var tag=item[1]
		var at=camera.to_local(tag.global_position)
		var point=field_height/(maxf(.5,-at.z)*tall)
		var size=Vector2(tag.font.get_string_size(tag.text,HORIZONTAL_ALIGNMENT_LEFT,-1,tag.font_size).x,tag.font_size*1.25)*tag.pixel_size*point
		var box=Rect2(Vector2(at.x,-at.y)*point-size*.5,size).grow(3.)
		if taken.any(func(x):return x.intersects(box)):tag.visible=false
		else:taken.append(box)
func under(dist):
	var spot:Vector3=route.loc(dist+7.,0.)
	var ahead:Vector3=(route.center(dist+16.)-route.center(dist-2.)).normalized()
	var up:Vector3=route.right(dist+7.).cross(ahead).normalized()
	var c=camera.global_transform
	var flip=func(v):return v-up*2.*v.dot(up)
	eye.global_transform=Transform3D(Basis(flip.call(c.basis.x),-flip.call(c.basis.y),flip.call(c.basis.z)),c.origin-up*2.*(c.origin-spot).dot(up))
	eye.fov=camera.fov
	RenderingServer.global_shader_parameter_set("road_plane",Vector4(up.x,up.y,up.z,up.dot(spot)-.12))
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

# 煙貼著路面：從路面淡入，最濃的地方離地至少半個煙團高。剛冒出來的煙很低，
# 只把下半截壓扁的話，最濃的那一排會貼在地上，變成一條水平切邊。
func haze(mesh,p,r,u,c,height):
	var tall=u.length()
	var rise=maxf(height,tall*.55)
	p+=u/maxf(.01,tall)*(rise-height)
	var low=minf(1.,rise/maxf(.01,tall))
	for step in range(12):
		var a=TAU*step/12.
		var b=TAU*(step+1)/12.
		mesh.surface_set_color(c);mesh.surface_add_vertex(p)
		mesh.surface_set_color(Color(c,0.0))
		mesh.surface_add_vertex(p+r*cos(a)+u*sin(a)*(1. if sin(a)>0. else low))
		mesh.surface_add_vertex(p+r*cos(b)+u*sin(b)*(1. if sin(b)>0. else low))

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
		# 車子停著（暫停後倒數）就不冒煙，不然會在原地堆成一團
		if time-last_puff>.036&&(puffs.is_empty()||tyres[0].distance_to(puff_spot)>.25):
			puff_spot=tyres[0]
			for side in [-1,1]:
				var patch=tyres[0 if side<0 else 1]
				puffs.append([time,patch+Vector3.UP*.10,Vector3(0,1.03-route.rainfall*.46,0)+rear*(.76+skid*1.24)+axle*(1.21*side+float(k[4])*1.53+rng.randf_range(-.5,.5)),rng.randf_range(.42,.76),.16+.39*skid])
			last_puff=time
	else:wheel_marks=[]  # Older stripes still own the previous tyre pair.
	if absf(impact)>.29&&time-last_spark>.115:
		last_spark=time
		var contact=k[-1] if route.cfg.has("series") else 0.
		var point=origin+rear*.83+axle*signf(impact)+Vector3.UP*.42
		if absf(contact)>.66&&absf(contact)<1.25&&absf(impact)<.78:
			point=origin+rear*signf(contact)*2.25+axle*signf(impact)*.45+Vector3.UP*.32
		for i in 12:
			sparks.append([time,point,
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
			var height=.08+t*puff[2].y
			opacity*=smoothstep(0.,.07,t)   # 剛離開輪胎時淡入
			haze(smoke,p,right*r*1.54,up*r*.85,Color(.72,.79,.91,opacity*.74),height)
			haze(smoke,p+up*.23+right*r*.40,right*r*.82,up*r*.69,Color(.62,.71,.82,opacity*.49),height+.21)
		smoke.surface_end()
	jets.begin()
	glow.clear_surfaces()
	glow.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1,1]:
		var emitter=shell.to_global(car.get_meta("mounts")["LampL" if side<0 else "LampR"])
		var strength=.89 if brake else .22
		if brake&&k[2]>16:
			var brake_tail=rear*minf(.88,k[2]*.010)+axle*k[4]*.49
			soft(glow,emitter+brake_tail*.42,brake_tail*.61,up*.039,Color(1.,.023,.014,.37))
		soft(glow,emitter,right*.59,up*.106,Color(1.,.033,.016,strength))
		soft(glow,emitter,right*.86,up*.032,Color(1.,.13,.045,strength*.91))
		if throttle>.01||kick>.15:
			var tip=shell.to_global(car.get_meta("mounts")["JetL" if side<0 else "JetR"])
			var fire=maxf(throttle,kick*1.15)
			var dir=rear*fire*(.87+.19*sin(76.*time+side))
			var tint=Color("28ceff") if throttle>.1 else Color("ff9223")
			soft(glow,tip,right*.24*fire,up*.20*fire,Color(tint,.32))
			jets.add(tip,rear.normalized(),camera.global_position,camera.global_basis.x,time,fire,0. if throttle>.1 else 1.,side+1)
	for i in vehicles.size():
		var opponent=vehicles[i]
		if i==player||!opponent.visible||pack[i][0]<d+1.||pack[i][0]>d+58.:continue
		for side in [-1,1]:
			var p=opponent.get_node("Suspension").to_global(opponent.get_meta("mounts")["LampL" if side<0 else "LampR"])
			soft(glow,p,right*.58,up*.17,Color(1.,.028,.013,.51))
			if pack[i][16]>.05:
				var tip=opponent.get_node("Suspension").to_global(opponent.get_meta("mounts")["JetL" if side<0 else "JetR"])
				soft(glow,tip,right*.28,up*.22,Color(.046,.5,1.,.32))
				jets.add(tip,opponent.global_basis.z.normalized(),camera.global_position,camera.global_basis.x,time,pack[i][16],0.,i*2+side+3)
	for spark in sparks:
		var t=time-spark[0]
		var point=spark[1]+spark[2]*t-Vector3.UP*6*t*t
		var q=point-spark[2]*.062
		quad(glow,point+up*.017,point-up*.017,q,q,Color(1,.73,.09,max(0.,1.-t*2.4)),Color(1,.26,.04,.04))
	glow.surface_end()
	jets.finish()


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
	var loading=clampf(.43+absf(load)*5.+absf(pitch)*6.5,.1,.96)
	var rubber=c.get_meta("tire_finish")
	if rubber:rubber.set_shader_parameter("patch_length",Coach.contact_size(loading))
	for j in 4:
		var tire=tires[4*i+j]
		var radius:float=tire.get_meta("rest").y*scale3.y
		var patch:Vector3=patches[j]
		var steering=clampf(-k[15]*.26+k[4]*.50,-.54,.54) if j<2 else 0.
		tire.position=c.to_local(patch+up*radius)
		Coach.roll(tire,steering,-st[2]/radius)
		var whirl=tire.get_node_or_null("Upright/Whirl")
		if whirl&&whirl.visible!=(k[2]>13.):
			whirl.visible=k[2]>13.
			for part in tire.get_children():
				if part.has_meta("spokes"):part.visible=!whirl.visible
		var length=Coach.contact_size(loading+(1. if j<2 else -1.)*pitch*5.+(-1. if j%2==0 else 1.)*load*7.)
		var along=forward.rotated(up,steering)
		soft(occlusion,patch+up*.01,axis.rotated(up,steering)*(.224 if j<2 else .248),along*length*2.7,Color(.001,.002,.005,.99))
		soft(occlusion,patch+up*.013,axis*.385,along*.548,Color(.003,.005,.01,.94))
		soft(occlusion,patch+up*.022-axis*.55*signf(j%2-.5),axis*1.06,forward*1.8,Color(.003,.005,.01,.87))

