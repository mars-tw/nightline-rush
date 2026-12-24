extends SceneTree
var g
var ticks=0
var samples=0
var max_gap=-1.
var min_gap=1.
var max_roll=0.
var error_count=0
var dir
var camera_frames=0
var drills=[]
var verify=false

func _initialize():call_deferred("run")
func poke(id,xy,down):
	var active=g.pad.fingers.has(id)
	if !down&&!active:return
	var e
	if down&&active:e=InputEventScreenDrag.new()
	else:
		e=InputEventScreenTouch.new()
		e.pressed=down
	e.index=id
	e.position=g.ui.position+g.ui.scale*xy
	g._input(e)

func steer(a):
	var pad=g.pad
	if !pad.fingers.has(3):poke(3,pad.stick,true)
	var delta=signf(a.turn)*[0.,21.,40.,58.,79.][int(absf(a.turn))]
	poke(3,pad.stick+Vector2(delta,absf(delta)*.3),true)
	poke(8,pad.brake if a.action==1 else pad.nitro,a.action>0)
	g.pos=a.cars.duplicate(true)
	g.countdown=-a.tick*.05
	for n in 3:g.mask=g.controls(1./60.)
	if g.mask!=int(a.mask):
		if error_count<4:printerr("GESTURE MISMATCH ",g.track," ",a.tick," ",g.mask," ",a.mask," ",a.turn," ",a.action)
		error_count+=1
	ticks+=1

func contact():
	var course=g.world.course
	var car=g.world.vehicles[0]
	max_roll=maxf(max_roll,absf(car.get_node("Suspension").rotation.z))
	for i in 4:
		var tyre=g.world.tires[i]
		var radius=tyre.get_meta("rest").y*car.scale.y
		var p=tyre.global_position-car.basis.y.normalized()*radius
		var gap=p.y-course.asphalt_y(p,g.pos[0][0])
		samples+=1
		max_gap=maxf(max_gap,gap)
		min_gap=minf(min_gap,gap)

func snap(key):
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dir+"/"+key+".png")
	await process_frame

func run():
	var args=OS.get_cmdline_user_args()
	var soundtrack=args.has("--soundtrack")
	var fps=30 if soundtrack else 60
	dir=args[-1]
	var clips=JSON.parse_string(FileAccess.get_file_as_string(dir+"/thumb-film.json"))
	verify=args.has("--verify")
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	for i in 180:
		await process_frame
		if g.p.has("car"):break
	if g.p.is_empty():quit(2);return
	g.replaying=true;g.lang=0;g.qa_mode="tour";g.showroom=false
	g.preferences={"style":0,"response":1,"layout":1,"haptics":false,"mirrored":false}
	g.ctx=clips[0].profile;g.p=g.ctx.p;g.track=9
	if args.has("--screens"):
		g.drive_settings()
		await snap("controls")
		g.school()
		await snap("school")
	if !verify:print("THUMB_START ",Engine.get_frames_drawn())
	if soundtrack:
		g.loop.set_level(3)
		g.music_room()
		for j in 5*fps:await process_frame
		clips=[clips[1],clips[2],clips[11]]
	for i in (12 if verify else 3):
		if !verify&&args.has("--coast-only")&&i!=0:continue
		var c=clips[i]
		g.ctx=c.profile;g.p=c.profile.p;g.track=c.track
		g.m=g.missions[c.id]
		g.training=1 if i==0 else (2 if i==2 else 0)
		if soundtrack:g.training=0
		g.handle_packet(c.packet)
		if soundtrack:
			print("CUE ",Engine.get_frames_drawn()," ",g.loop.NAMES[g.loop.selected][1])
			for j in 3*fps:
				g.countdown=3.-j/float(fps)
				g.controls(1./fps)
				g.render_race(1./fps)
				await process_frame
		var lessons=[]
		for mode in [1,2]:lessons.append(load("res://corner_school.gd").new().start(mode,c.packet.cfg))
		var prev=-1
		var start=[0,42,24][i] if !verify&&!soundtrack else 0
		var limit=c.frames.size()-1 if verify else start+(160 if soundtrack else 200)
		for j in (limit if verify else limit*fps/20):
			var t=float(j) if verify else j*20./fps
			var n=floori(t)
			var a=c.frames[n]
			var b=c.frames[n+1]
			g.snap=a
			if n!=prev:
				steer(a)
				for lesson in lessons:lesson.update(a.tick,a.cars[0])
				prev=n
			g.pos=a.cars.duplicate(true)
			for k in g.pos.size():
				for col in [0,1,2,3,4,5,10,14,15,16,17,18,22,23,24]:
					g.pos[k][col]=lerpf(a.cars[k][col],b.cars[k][col],t-n)
			g.render_race(.05 if verify else 1./fps)
			contact()
			if verify||n<start:continue
			if args.has("--screens"):
				if j in [228,284,390,476]:await snap("run-%d-%d"%[i,j])
				continue
			await process_frame
			camera_frames+=1
		drills.append([c.track,lessons[0].score,lessons[1].score,lessons[0].bends.size()])
		print("SECTION ",c.track," ticks ",ticks," errors ",error_count," pose ",g.meta.place.text)
	if !verify:print("THUMB_END ",Engine.get_frames_drawn())
	var proof={"ticks":ticks,"mismatch":error_count,"contacts":samples,"max_mm":max_gap*1000,"min_mm":min_gap*1000,"roll_rad":max_roll,"drills":drills,"rendered":camera_frames}
	print("DRIVE ",proof)
	var out=FileAccess.open(dir+("/touch-proof.json" if verify else ("/coast-proof.json" if args.has("--coast-only") else "/film-proof.json")),FileAccess.WRITE)
	out.store_string(JSON.stringify(proof,"  "));out.close()
	g.clear("wait");g.loop.stop()
	await process_frame
	await process_frame
	quit(1 if error_count>0||max_gap>.003||min_gap<-.010||max_roll<.008 else 0)
