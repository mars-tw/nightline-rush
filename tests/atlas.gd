extends SceneTree
var g
var d
var errors=[]
func _initialize():call_deferred("run")
func check(ok,key):
	if !ok:
		errors.append(key)
		printerr("CHECK FAILED ",key)
func shot(file):
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(d+"/"+file+".png")
	await process_frame

func run():
	var args=OS.get_cmdline_user_args()
	d=args[-1]
	DirAccess.make_dir_recursive_absolute(d)
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	for i in 200:
		await process_frame
		if g.p.has("car"):break
	if g.p.is_empty():quit(2);return
	g.replaying=true;g.lang=0;g.qa_mode="tour";g.showroom=false
	var save=JSON.stringify(g.p)
	g.garage()
	await shot("garage")
	g.atlas.open(g,"legend15")
	var a=g.atlas
	var count=0
	for group in a.groups:count+=group.size()
	check(count==87&&a.groups[0].size()==16,"groups")
	await shot("aureus")
	a.open(g,"c01")
	a.key(KEY_P)
	check(a.showing_print,"artwork mode")
	await shot("kestrel")
	for k in 3:
		a.key(KEY_F)
		check(a.close_view==k+1&&!a.showing_print,"detail")
		await shot(["wheel","head","tail"][k])
	a.key(KEY_RIGHT)
	check(a.close_view==3&&a.last_id=="c02","detail comparison")
	a.key(KEY_LEFT)
	a.key(KEY_P)
	check(a.showing_print&&!a.close_view,"print after detail")
	a.key(KEY_RIGHT)
	check(a.last_id=="c02"&&a.showing_print,"browse original prints")
	a.angle(1)
	check(!a.showing_print&&!a.primer,"return to paint")
	await shot("vortex")
	a.open(g,"legend15")
	a.angle(2)
	await shot("aureus-rear")
	a.key(KEY_RIGHT)
	check(a.last_id=="legend00","wrap")
	a.key(KEY_SPACE)
	a.angle(1)
	await shot("unmarked")
	a.key(KEY_LEFT)
	check(a.last_id=="legend15"&&a.primer&&a.view==1,"compare")
	for index in 5:
		a.select_group(index)
		a.cycle(-1)
		check(g.current=="atlas"&&g.world.hero.get_meta("shell")==a.last_id,"select")
	a.open(g,"legend05")
	a.angle(0)
	a.neutral()
	await shot("spider")
	a.open(g,"legend07")
	await shot("wagon")
	g.lang=1
	a.open(g,"legend04")
	await shot("english")
	a.open(g,"c01")
	a.choose()
	check(g.current=="garage","owned")
	check(JSON.stringify(g.p)==save,"gallery mutated career")
	g.lang=0
	g.book.select(15);await shot("story")
	g.begin_kit("c01")
	g.edit_slot(2,3);g.edit_slot(4,2)
	await shot("kit")
	g.kit_white=true;g.kit_page()
	check(g.world.hero.has_node("Wing3")&&g.world.hero.has_node("Stripe2"),"clay mounts")
	await shot("white")
	g.kit_white=false;g.kit_page()
	for loc in 4:
		var mark={"decal":"d01","position":loc,"x":0.,"scale":1.,"angle":0.,"mirror":false,"alpha":1.}
		g.world.garage(g.C.cars["c01"],mark,true,g.kit_values,0)
		var pigment=g.world.hero.get_meta("moving_paint")
		check(pigment.get_shader_parameter("badge_center").w==loc+1,"projected mount")
		g.world.garage_angle=-.1
		if loc==1:await shot("decal")
	g.kit_page()
	var initial=g.film_id
	for turn in 6:
		g.edit_slot(5,1)
		var mode=(initial+turn+1)%6
		check(g.film_id==mode,"wrap control")
		var painted=0
		for material in g.world.hero.get_meta("coats"):
			var image=material.get_shader_parameter("artwork")
			if image!=null:
				painted+=1
				var car=g.C.cars["c01"]
				var panel=4 if mode else int(car.livery.panel)
				check(image.resource_path=="res://art/lacquer/panel%d.png"%panel,"original bitmap")
				var row=mode-1 if mode else int(car.livery.row)
				check(material.get_shader_parameter("panels").w==float(row),"selected artwork")
		check(painted==(0 if mode==5 else 1),"paint layer count")
		if mode==1||mode==5:await shot("wrap%d"%mode)
	check(JSON.stringify(g.p)==save,"preview mutated career")
	print("ATLAS ",count," fails ",errors.size())
	g.clear("wait");g.loop.stop()
	g.queue_free()
	await process_frame
	await process_frame
	await create_timer(.5).timeout
	quit(1 if !errors.is_empty() else 0)
