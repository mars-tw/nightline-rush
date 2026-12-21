extends SceneTree
var g
var folder
var movie=false
var bad=[]
var frame_count=0

func _initialize():call_deferred("run")
func check(ok,msg):
	if !ok:
		printerr("FAIL ",msg)
		bad.append(msg)
func profile(view):
	g.p=view.p;g.ctx=view

func take(name,frames=0):
	if movie:
		for j in frames:
			await process_frame
			frame_count+=1
		return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder+"/"+name+".png")
	await process_frame

func run():
	var args=OS.get_cmdline_user_args()
	folder=args[-1]
	movie=args.has("--film")
	var data=JSON.parse_string(FileAccess.get_file_as_string(folder+"/rivals.json"))
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	for i in 180:
		await process_frame
		if g.p.has("car"):break
	if g.p.is_empty():quit(2);return
	g.replaying=true;g.lang=0;g.qa_mode="tour";g.showroom=false
	g.preferences={"style":1,"response":1,"layout":1,"haptics":false,"mirrored":false}
	profile(data.profile)
	g.home()
	await process_frame
	print("RIVALS_START ",Engine.get_frames_drawn())
	if !movie:
		await take("home")
		g.races();await take("races")
		g.garage();await take("garage")
	g.begin_kit("c01")
	await take("factory",36)
	for i in 5:
		g.edit_slot(i,[6,1,3,2,2][i])
		g.world.garage_angle=-.73
		if movie:await take("edit",11)
	check(g.world.hero.get_meta("fit")==[6,1,3,2,2],"kit mesh")
	await take("custom",42)
	if !movie:
		g.world.garage_angle=2.62
		await take("custom-nose")
	for i in 3:
		var c=data.video[i]
		profile(c.profile)
		g.select_contract(i)
		check(g.world.hero.get_meta("fit")==c.packet.grid[1].kit.map(func(x):return int(x)),"prize matches NPC")
		await take("driver-"+str(i),48)
		g.m=g.missions[c.id];g.track=c.track
		g.handle_packet(c.packet)
		check(g.world.vehicles.size()==6,"six cars")
		check(g.world.vehicles[1].get_meta("fit")==c.packet.grid[1].kit.map(func(x):return int(x)),"AI fit")
		check(g.meta.has("radar"),"minimap")
		var captured=false
		for j in (300 if movie else 270):
			var t=j*20./30.
			var n=floori(t)
			var a=c.frames[n]
			var b=c.frames[n+1]
			g.snap=a;g.pos=a.cars.duplicate(true);g.mask=int(a.mask)
			g.countdown=-j/30.
			for k in g.pos.size():
				for col in [0,1,2,3,4,5,10,14,15,16,17,18,22,23,24]:
					g.pos[k][col]=lerpf(a.cars[k][col],b.cars[k][col],t-n)
			g.pad.contact(0,g.pad.stick+Vector2(79 if g.mask&2 else -79,0),g.mask&3!=0)
			g.pad.contact(1,g.pad.brake,g.mask&12!=0)
			g.pad.contact(2,g.pad.nitro,g.mask&16!=0)
			g.pad.sample(.1,g.pos[0][2],g.pos[0][5],0,g.countdown,g.pos[0][21])
			g.render_race(1./30.)
			if movie:
				await process_frame
				frame_count+=1
			else:
				if j in [81,131,204,251]:await take("race-%d-%d"%[i,j])
				if !captured&&absf(a.cars[0][-1])>=1:
					captured=true;await take("hit-"+str(i))
		profile(c.after)
		g.results()
		check(g.current=="trophy","results")
		await take("prize-"+str(i),39)
		print("ROUND ",c.track," ",c.after.out.unlock)
	print("RIVALS_END ",Engine.get_frames_drawn()," frames ",frame_count," failures ",bad.size())
	g.clear("wait");g.loop.stop()
	await create_timer(.25).timeout
	quit(0 if bad.is_empty() else 1)
