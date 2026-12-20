extends SceneTree
var g
func _initialize():call_deferred("movie")
func movie():
	var dir=OS.get_cmdline_user_args()[-1]
	var clips=JSON.parse_string(FileAccess.get_file_as_string(dir+"/tour-film.json"))
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	for i in 160:
		await process_frame
		if g.p.has("car"):break
	if g.p.is_empty():quit(2);return
	g.replaying=true;g.lang=0;g.qa_mode="tour";g.showroom=false
	var fps=30
	print("TOUR_START ",Engine.get_frames_drawn())
	for i in 3:
		var c=clips[i]
		g.ctx=c.profile;g.p=c.profile.p
		g.region_tab(i)
		for j in 36:await process_frame
		g.tour_car()
		for j in 51:
			g.world.garage_angle=-.36+.013*j
			await process_frame
		g.m=g.missions[c.id]
		g.handle_packet(c.packet)
		for j in 270:
			var t=j*20./fps
			var n=floori(t)
			var a=c.frames[n];var b=c.frames[n+1]
			g.snap=a;g.pos=a.cars.duplicate(true);g.mask=int(a.mask)
			g.countdown=-float(j)/fps
			for k in g.pos.size():
				for col in [0,1,2,3,4,5,10,14,15,16,17,18,22,23,24]:
					g.pos[k][col]=lerpf(g.pos[k][col],b.cars[k][col],t-n)
			g.pad.contact(0,g.pad.stick+Vector2(74 if g.mask&2 else -74,0),g.mask&3!=0)
			g.pad.contact(1,g.pad.brake,g.mask&12!=0)
			g.pad.contact(2,g.pad.nitro,g.mask&16!=0)
			g.pad.sample(.10,g.pos[0][2],g.pos[0][5],0,g.countdown)
			if j==219:g.meta.radar.full=true
			g.render_race(1./fps)
			await process_frame
		print("SECTION ",i," SCORE ",g.pos[0][25])
	print("TOUR_END ",Engine.get_frames_drawn())
	g.clear("wait");g.loop.stop()
	quit()
