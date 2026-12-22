extends SceneTree
func _initialize():call_deferred("test")
func test():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	for n in 360:
		await process_frame
		if !g.p.is_empty()&&!g.busy:break
	assert(g.local&&g.p.has("campaign21"))
	g.black.enter();g.black.skip();g.black.chapter(0);g.black.select(0)
	g.qa_mode="mobile"
	g.meter.lab=true
	g.black.launch()
	var race=false
	var sampled=0
	for n in 13200:
		await process_frame
		if g.current=="race":
			assert(g.packet.cfg.black21.mode=="hunt")
			race=true
			sampled+=1
		elif race&&g.current in ["bp_dialog","bp_result"]:break
	assert(race&&sampled>30)
	if g.black.speaking:g.black.skip()
	assert(g.current=="bp_result"&&g.ctx.out.bp.i==0)
	assert(g.ctx.out.ok&&g.p.campaign21.stars.has("0"))
	var stars=g.p.campaign21.stars["0"]
	var cash=g.p.gold
	g.black.hub()
	g.send({"op":"profile"},g.home)
	for n in 240:
		await process_frame
		if !g.busy:break
	assert(g.p.campaign21.stars.get("0",0)==stars&&g.p.gold==cash)
	print("BP_WIRE_OK frames=",sampled," stars=",stars," CR=",cash)
	g.loop.stop()
	for sound in [g.engine,g.tires_audio,g.road_noise,g.contact_audio]:
		sound.stop();sound.stream=null
	g.queue_free()
	await create_timer(.35).timeout
	quit()
