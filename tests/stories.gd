extends SceneTree
var g
var d
var movie=false
var frame_count=0
var fails=[]
func _initialize():call_deferred("run")
func check(ok,why):
	if !ok:
		fails.append(why)
		printerr("CHECK FAILED ",why)
func set_profile(v):g.ctx=v;g.p=v.p
func shot(key,frames=0):
	if movie:
		for j in frames:
			await process_frame
			frame_count+=1
		return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(d+"/"+key+".png")
	await process_frame
func run():
	var args=OS.get_cmdline_user_args()
	d=args[-1]
	movie=args.has("--film")
	var data=JSON.parse_string(FileAccess.get_file_as_string(d+"/campaign.json"))
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	for i in 200:
		await process_frame
		if g.p.has("car"):break
	if g.p.is_empty():quit(2);return
	g.replaying=true;g.qa_mode="tour";g.showroom=false;g.lang=0
	g.preferences={"style":1,"response":1,"layout":1,"haptics":false,"mirrored":false}
	set_profile(data.fresh)
	g.home()
	if !movie:await shot("home")
	g.book.board()
	check(g.current=="book"&&g.book.total()==0,"clean start")
	print("BOOK_START ",Engine.get_frames_drawn())
	await shot("roster",55)
	if !movie:
		g.book.select(15);await shot("lock")
		g.book.select(0);await shot("first")
	set_profile(data.end)
	for j in 4:
		g.book.person=1
		g.book.open_stage(j)
		check(g.world.hero.get_meta("fit")==g.C.npc[1].career.forms[j].kit.map(func(x):return int(x)),"preview")
		await shot("sun-"+str(j),35)
	if !movie:
		for i in 16:
			g.book.select(i)
			check(g.book.step==3,"final page")
			check(g.world.hero.get_meta("fit")==g.C.cars[g.C.stories.roster[i].key].kit.map(func(x):return int(x)),"final body")
			await shot("driver-"+str(i))
		g.lang=1;g.book.board();await shot("board-en")
		g.book.select(15);await shot("end-en")
		g.lang=0
	for c in data.films:
		var m=g.missions[c.id]
		if movie&&c.id not in ["d012","d113","d154"]:continue
		set_profile(c.profile)
		g.book.select(int(m.person))
		check(g.book.step==int(m.stage),"progress")
		await shot("before-"+c.id,61)
		g.m=m;g.track=c.packet.cfg.track
		g.handle_packet(c.packet)
		check(g.world.vehicles[1].get_meta("fit")==c.packet.grid[1].kit.map(func(x):return int(x)),"opponent")
		check(g.world.vehicles[1].get_node("RacerTag").text.contains(g.l(g.C.npc[m.person].name)),"driver name")
		for j in 243:
			var t=j*2./3.
			var n=floori(t)
			var a=c.frames[n];var b=c.frames[n+1]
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
			elif j in [98,155,222]:await shot("race-"+c.id+"-"+str(j))
		set_profile(c.after)
		g.results()
		check(g.current=="chapter_end","results")
		await shot("after-"+c.id,70)
		print("EPISODE ",c.id," ",c.after.out.time)
	set_profile(data.end)
	g.book.board()
	check(g.book.total()==16,"collection")
	await shot("complete",57)
	g.book.epilogue()
	check(g.current=="book","epilogue")
	if !movie:await shot("epilogue")
	set_profile(data.owned)
	g.garage()
	await shot("owned",62)
	print("BOOK_END ",Engine.get_frames_drawn()," frames ",frame_count," failures ",fails.size())
	g.clear("wait");g.loop.stop()
	await create_timer(.25).timeout
	quit(0 if fails.is_empty() else 1)
