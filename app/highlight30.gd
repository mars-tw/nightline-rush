# SPDX-License-Identifier: AGPL-3.0-only
extends RefCounted
# 保留原生引擎送來的最後六秒，最遠回看 350 公尺。只驅動原場景，
# 不開第二場、不重送操作，也不呼叫結算或獎勵。
const SHOTS=[["高空追焦","Overhead"],["迎面跟拍","Lead car"],["貼地追車","Low chase"]]
const STEP=.05
var frames=[]
var recording=false
var cursor=0
var head=0.
var shot=0
var manual=-1
var portion=0.
var side=1.
var last_shot=-1
var readout:Label
var speed=1.
var still=0.
var frozen=false
var freeze_key
var capture_key

func reset():
	frames.clear()
	recording=false
	readout=null

func begin(g):
	recording=!g.m.has("trial35")&&g.world.ride!=null&&!g.training&&!g.packet.cfg.has("black21")&&g.m.get("kind","") not in ["chronicle","contract","tour"]
	if recording:g.world.course.keep_finish=true

func capture(packet,player,input):
	if !recording:return
	var d=packet.cars[player][0]
	# 狀態封包抵達後不再修改，畫面內插另取副本。
	frames.append([int(packet.tick),packet.cars,input])
	while frames.size()>1&&(packet.tick-frames[0][0]>120||d-frames[0][1][player][0]>350.):
		frames.pop_front()

func ready(g):
	return recording&&frames.size()>1&&g.world!=null&&g.world.ride!=null

func _prepare(g):
	g.show_world(true)
	g.backdrop.texture=g.SKY
	var ride=g.world.ride
	ride.director=self
	ride.names=false
	ride.init_done=false
	ride.yaw_angles.clear()
	ride.stripes.clear()
	ride.puffs.clear()
	ride.sparks.clear()
	ride.wheel_marks.clear()
	ride.last_puff=-1.
	ride.last_spark=-1.
	g.dry_road()
	if ride.lens:
		g.scene_view.material=ride.lens
		# 電視轉播鏡位沒有駕駛受撞的紅光。
		for param in ["speed","boost","bend","damage"]:ride.lens.set_shader_parameter(param,0.)

# 凍結終點的真實車姿供結算頁使用。以車寬和前後懸修正構圖，
# 讓鏡頭保留在車道內，長車、寬螢幕也不會壓到右側的選項。
func settle(g,tx=.265):
	if !ready(g):return
	_prepare(g)
	shot=3
	var last=frames.back()
	var me=last[1][g.player]
	side=1. if me[1]<0. else -1.
	g.world.ride.last_speed=me[2]
	g.world.drive(last[1],g.player,.001,last[2])
	var camera=g.world.camera
	var car=g.world.vehicles[g.player]
	var plan=g.C.cars[g.packet.grid[g.player].id].shell
	var aspect=float(g.vp.size.x)/g.vp.size.y
	var corners=[]
	for x in [-1.,1.]:
		for y in [0.,1.]:
			for z in [-plan.base*.5-plan.fore,plan.base*.5+plan.aft]:
				var offset=Vector3(x*plan.width*.5,y*plan.height,z)*.01
				corners.append(car.global_position+car.global_basis.orthonormalized()*offset)
	for pass_id in 5:
		var bounds=Rect2()
		for n in corners.size():
			var at:Vector3=camera.to_local(corners[n])
			var point=Vector2(at.x,-at.y)/maxf(.1,-at.z)
			if n==0:bounds.position=point
			else:bounds=bounds.expand(point)
		var half=clampf(bounds.size.x/(2.*.445*aspect),.21,.61)
		var center=bounds.get_center()
		camera.fov=rad_to_deg(2.*atan(half))
		camera.rotate_y(atan((tx-.5)*2.*aspect*half)-atan(center.x))
		camera.rotate_object_local(Vector3.RIGHT,atan(.2*half)-atan(center.y))
	g.vp.render_target_update_mode=SubViewport.UPDATE_ONCE

func play(g):
	if g.current!="results"||!ready(g)||g.busy:return
	g.clear("highlight")
	_prepare(g)
	cursor=0
	still=0.
	head=float(frames.front()[0])
	last_shot=-1
	manual=-1
	frozen=false
	g.world.ride.last_speed=frames.front()[1][g.player][2]
	var k=g.kit
	var y=k.safe.y+4.
	k.place(g.tr2("回成績","Results"),finish.bind(g),Rect2(k.left(),y,100,k.HIT),"quiet",16)
	k.place(g.tr2("換鏡頭","Camera"),cycle,Rect2(k.right()-114,y,114,k.HIT),"on",16)
	var width=k.right()-k.left()-234.
	readout=g.txt(k.left()+110.,y,width,k.HIT,"",16,k.WHITE,false,1)
	readout.add_theme_color_override("font_outline_color",Color("080f20"))
	readout.add_theme_constant_override("outline_size",6)
	var row=k.line(k.column(Rect2(k.size.x*.5-205.,k.bottom()-k.HIT-3.,410.,k.HIT),0),8)
	freeze_key=k.key(row,g.tr2("暫停","Pause"),freeze.bind(g),"on",15)
	k.key(row,g.tr2("倒退半秒","Back 0.5 s"),rewind.bind(g),"plain",14)
	capture_key=k.key(row,g.tr2("拍照","Capture"),take_photo.bind(g),"main",15)
	k.key(row,g.tr2("相簿","Album"),show_album.bind(g),"plain",15)
	tick(g,0.)

func freeze(g):
	frozen=!frozen
	freeze_key.text=g.tr2("播放","Play") if frozen else g.tr2("暫停","Pause")
	if frozen:g.sound.quiet()
	elif head>=float(frames.back()[0]):rewind_to(g,float(frames.front()[0]))

func take_photo(g):
	if !frozen:freeze(g)
	g.photos.take()

func show_album(g):
	if !frozen:freeze(g)
	g.photos.album()

func rewind(g):
	if !frozen:freeze(g)
	rewind_to(g,maxf(float(frames.front()[0]),head-10.))

func rewind_to(g,at):
	head=at
	cursor=0
	still=0.
	last_shot=-1
	_prepare(g)
	draw_frame(g,0.)

func cycle():
	manual=(shot+1)%SHOTS.size()

func finish(g):
	if g.current!="highlight":return
	readout=null
	g.menu.results(g.menu.last_result,true)

func tick(g,dt):
	if !ready(g):finish(g);return
	if frozen:
		if manual>=0&&manual!=shot:draw_frame(g,0.)
		return
	draw_frame(g,dt)

func draw_frame(g,dt):
	var end=float(frames.back()[0])
	if head>=end&&dt>0.:
		still+=dt
		if still>=.45:finish(g)
		return
	var start=float(frames.front()[0])
	var progress=(head-start)/maxf(1.,end-start)
	speed=1.-.68*smoothstep(.62,.96,progress)
	var advance=minf(.125,dt)*speed
	head=minf(end,head+advance/STEP)
	while cursor+2<frames.size()&&frames[cursor+1][0]<head:cursor+=1
	var a=frames[cursor]
	var b=frames[cursor+1]
	var between=(head-a[0])/maxf(1.,b[0]-a[0])
	var cars=a[1].duplicate(true)
	for i in cars.size():
		for j in [0,1,2,3,4,14,15,16,17,18,23,24]:
			cars[i][j]=lerpf(a[1][i][j],b[1][i][j],between)
	var me=cars[g.player]
	shot=manual if manual>=0 else mini(2,int(progress*3.))
	portion=progress if manual>=0 else clampf(progress*3.-shot,0.,1.)
	if shot!=last_shot:
		side=1. if me[1]<0. else -1.
		last_shot=shot
	g.world.drive(cars,g.player,advance,a[2])
	if !frozen&&g.audio_ready:g.sound.rev(float(me[18])*(.7+speed*.3),-7.)
	readout.text=g.tr2("重播","REPLAY")+"   ·   "+g.l(SHOTS[shot])+"   ·   %d km/h"%roundi(me[2]*3.6)

# 套在同一台 3D 攝影機，車輪、懸吊、路面和粒子延用比賽本身。
func frame_camera(camera,route,me):
	var u=smoothstep(0.,1.,portion)
	var offset:Vector3
	match shot:
		0:
			offset=Vector3(side*(4.2-u*3.3),4.95-u*1.95,-10.+u*2.4)
			camera.fov=42.-u*6.
		1:
			offset=Vector3(side*(1.35+u*3.1),1.62-u*.67,6.9-u*2.15)
			camera.fov=35.+u*3.
		2:
			offset=Vector3(side*(3.65-u*2.35),.75+u*.46,-4.65-u*1.1)
			camera.fov=38.-u*6.
		_:
			offset=Vector3(side*4.95,1.73,-5.4)
			camera.fov=36.
	camera.position=route.loc(me[0]+offset.z,clampf(me[1]+offset.x,-6.88,6.88),offset.y)
	camera.look_at(route.loc(me[0],me[1],.76 if shot!=0 else 1.07))
	if shot==2:camera.rotate_object_local(Vector3.FORWARD,side*.025*(1.-u))
