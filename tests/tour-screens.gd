extends SceneTree
var game
var dir
func _initialize():call_deferred("exercise")
func snap(id):
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dir+"/"+id+".png")
func profile(d):
	game.p=d.p;game.ctx=d
func exercise():
	dir=OS.get_cmdline_user_args()[-1]
	var data=JSON.parse_string(FileAccess.get_file_as_string(dir+"/fixture.json"))
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	for i in 150:
		await process_frame
		if game.p.has("car"):break
	if game.p.is_empty():quit(2);return
	game.replaying=true
	game.lang=0;game.qa_mode="tour";game.showroom=false
	profile(data.profile)
	game.home()
	await snap("home")
	for i in 3:
		var record=data.regions[i]
		profile(record.start)
		game.region_tab(i)
		await snap("map-"+str(i))
		game.tour_car()
		await snap("car-"+str(i))
		game.tour_brief(game.missions[record.id])
		await snap("brief-"+str(i))
		game.handle_packet(record.packet)
		var want=[170,115,199][i]
		var shot=false
		for frame in record.demo:
			game.snap=frame;game.pos=frame.cars;game.countdown=-frame.tick*.05
			game.mask=int(frame.mask)
			game.pad.contact(12,game.pad.stick+Vector2(68 if game.mask&2 else -68,0),game.mask&3!=0)
			game.pad.contact(13,game.pad.brake,game.mask&12!=0)
			game.pad.contact(14,game.pad.nitro,game.mask&16!=0)
			game.controls(.15)
			game.render_race(.10)
			if frame.cars[0][0]>=want&&!shot:
				await snap("race-"+str(i))
				shot=true
			if frame.cars[0][0]>300:break
		game.meta.radar.full=true
		game.meta.radar.queue_redraw()
		await snap("full-"+str(i))
		profile(record.reward)
		game.m=game.missions[game.C.tour[i].ids[3]]
		game.results()
		await snap("prize-"+str(i))
	profile(data.finished)
	game.lang=1
	game.region_tab(2)
	await snap("completed")
	game.tour_brief(game.missions.tour34)
	await snap("brief-en")
	game.loop.stop()
	print("TOUR_UI_OK ",game.tour_wins()," victories, ",game.tour_stars()," stars")
	await create_timer(.2).timeout
	quit(0 if game.tour_wins()==12 else 1)

