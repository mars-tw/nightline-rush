# Explicit cloud gallery fixture. Never packaged in app/.
extends SceneTree
var g
var folder
func _initialize():call_deferred("run")
func shot(name):
	await process_frame
	await RenderingServer.frame_post_draw
	await process_frame
	await RenderingServer.frame_post_draw
	var image=root.get_texture().get_image()
	assert(image.save_png(folder+"/"+name+".png")==OK)
	print("BP_SCREEN ",name)
func run():
	folder=OS.get_cmdline_user_args()[-1]
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	for i in 180:
		await process_frame
		if g.p.has("campaign21")&&!g.busy:break
	assert(g.p.has("campaign21"))
	g.lang=0
	g.replaying=true
	g.native_enabled=true
	var b=g.black
	var s=b.save
	g.home()
	await shot("01-career")
	b.enter()
	await shot("02-cen")
	b.forward()
	b.forward()
	await shot("03-xuan")
	b.skip()
	for i in 80:s.stars[str(i)]=2+(i%2)
	for c in 8:s.choice[str(c)]=1;s.evidence.append(c)
	b.hub()
	await shot("04-chapters")
	b.chapter(7)
	await shot("05-apex")
	b.choose()
	await shot("06-fork")
	b.daily()
	await shot("07-daily")
	b.select(43)
	await shot("08-relay")
	b.select(73,true)
	await shot("09-elite")
	b.collection()
	await shot("10-parts")
	b.ch=5
	b.show_film(3,b.hub)
	b.film.tick(4.96)
	await shot("11-dyno")
	b.film.finish()
	for i in 8:
		s.built.append(i)
		g.p.cars.append(g.C.black21.acts[i].car)
		b.workshop(i)
		await shot("kit"+str(i))
	b.ch=7
	b.show_film(2,b.hub)
	b.film.tick(3.4)
	await shot("12-duel")
	b.film.finish()
	b.endings()
	await shot("13-endings")
	b.outro=2;b.ending_movie();b.film.finish()
	await shot("14-reveal")
	g.loop.stop()
	for sound in [g.engine,g.tires_audio,g.road_noise,g.contact_audio]:sound.stop();sound.stream=null
	g.queue_free()
	await create_timer(.2).timeout
	print("BP_GALLERY_OK")
	quit()
