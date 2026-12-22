# SPDX-License-Identifier: AGPL-3.0-only
# Headless scene wiring and input checks. No video or frame-rate claims.
extends SceneTree
var g
var scenes=0
var clips=0
func _initialize():call_deferred("run")
func verify(page):
	assert(g.current==page,g.current+" expected "+page)
	var buttons=[]
	for n in g.ui.get_children():
		if !(n is Button)||!n.visible:continue
		var rect=n.get_rect()
		assert(rect.position.x>=0.&&rect.position.y>=0.&&rect.end.x<=1440.&&rect.end.y<=810.&&rect.size.y>=44.,page+" "+n.text)
		for b in buttons:
			assert(!rect.intersects(b),page+" overlap "+n.text+str(rect))
		buttons.append(rect)
	scenes+=1
func run():
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	for n in 600:
		await process_frame
		if g.current=="home"&&g.p.has("campaign21"):break
	assert(g.p.has("campaign21"),"no local profile")
	var b=g.black
	b.enter();verify("bp_dialog");b.skip();verify("bp_hub")
	b.chapter(0);verify("bp_chapter");b.select(0);verify("bp_brief")
	b.story();verify("bp_film")
	b.film.tick(.55);b.film.finish();verify("bp_dialog")
	b.speaking=false;b.after=Callable()
	var save=b.save
	for n in 80:save.stars[str(n)]=3
	for c in 8:save.built.append(c);save.choice[str(c)]=1;save.evidence.append(c)
	save.erase("imperator")
	for lang in 2:
		g.lang=lang
		b.hub();verify("bp_hub")
		b.daily();verify("bp_daily")
		b.collection();verify("bp_collection")
		b.endings();verify("bp_ending")
		for c in 8:
			b.chapter(c);verify("bp_chapter")
			b.choose();verify("bp_choice")
			b.gallery();verify("bp_gallery")
			b.workshop(c);verify("bp_studio")
			for j in 10:
				b.select(c*10+j,j in [3,7,9]);verify("bp_brief")
				if j==4:b.choose();verify("bp_choice")
			await process_frame
	for c in 8:
		b.ch=c
		for shot in (7 if c==7 else 4):
			b.show_film(shot,b.hub);verify("bp_film")
			for j in 13:b.film.tick(.56)
			assert(g.world.camera.transform.is_finite())
			b.film.finish();verify("bp_hub")
			clips+=1
			await process_frame
	var inputs=JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[-1]))
	for r in inputs:
		g.m=g.missions.play0
		g.replaying=true
		g.handle_packet(r.start)
		g.countdown=-1.
		for f in r.frames:
			g.snap=f
			g.pos=f.cars
			g.render_race(.05)
		assert(g.world.camera.transform.is_finite())
		if g.packet.cfg.black21.mode=="relay":assert(b.switched)
		g.ctx.out=r.summary
		b.ch=int(r.summary.index/10)
		b.index=int(r.summary.index)
		b.results()
		if b.speaking:b.skip()
		verify("bp_result")
		await process_frame
	print("BP_UI_OK scenes=",scenes," films=",clips," races=",inputs.size())
	g.loop.stop()
	for sound in [g.engine,g.tires_audio,g.road_noise,g.contact_audio]:
		sound.stop();sound.stream=null
	g.queue_free()
	await create_timer(.3).timeout
	quit()
